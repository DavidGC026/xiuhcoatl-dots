# SPDX-License-Identifier: GPL-3.0-or-later
"""One recording worker. A pause ends both input streams, never just their clocks."""
from __future__ import annotations

import contextlib
import fcntl
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess as sp
import tempfile
import time


def audio_args(devices, path):
    # Two private FFmpeg inputs avoid changing the system routes or exposing a
    # new monitor device. A paused worker has no open microphone.
    cmd = ["ffmpeg", "-loglevel", "error", "-nostdin", "-n"]
    for source in devices:
        cmd += ["-f", "pulse", "-sample_rate", "48000", "-i", source]
    if len(devices) == 2:
        cmd += ["-filter_complex", "[0:a][1:a]amix=inputs=2:duration=longest:dropout_transition=0"]
    return cmd + ["-ar", "48000", "-ac", "2", "-c:a", "flac", str(path)]


def inspect(path):
    cmd = ["ffprobe", "-v", "error", "-show_entries",
           "stream=codec_type,width,height:format=duration", "-of", "json", str(path)]
    data = json.loads(sp.check_output(cmd, timeout=12, stderr=sp.DEVNULL))
    video = next((s for s in data["streams"] if s["codec_type"] == "video"), {})
    duration = float(data.get("format", {}).get("duration", 0))
    if not video.get("width") or not 0 < duration < 864000:
        raise ValueError("Segmento sin video")
    return (video["width"], video["height"]), duration, any(
        s["codec_type"] == "audio" for s in data["streams"])


def finalize(directory, target, pieces, audio):
    """Remux only. Preserve originals if the output cannot be verified or published."""
    video, sounds = [], []
    for number, duration in pieces:
        video.append(f"file {number}.mkv\nduration {duration:.6f}\n")
        if audio:
            sounds.append(f"file {number}.flac\nduration {duration:.6f}\n")
    if not video:
        raise ValueError("Sin fragmentos")
    (directory / "video.txt").write_text("".join(video))
    cmd = ["ffmpeg", "-nostdin", "-n", "-v", "error", "-f", "concat", "-safe", "1", "-i", "video.txt"]
    if audio:
        (directory / "audio.txt").write_text("".join(sounds))
        cmd += ["-f", "concat", "-safe", "1", "-i", "audio.txt",
                "-map", "0:v:0", "-map", "1:a:0",
                "-af", "aresample=async=1:first_pts=0,apad", "-c:a", "aac", "-b:a", "192k", "-shortest"]
    cmd += ["-c:v", "copy", "-movflags", "+faststart", "resultado.mp4"]
    sp.run(cmd, cwd=directory, check=True, stdin=sp.DEVNULL, stderr=sp.DEVNULL,
           timeout=max(60, sum(s for _, s in pieces)))
    result = directory / "resultado.mp4"
    _, length, sound = inspect(result)
    if bool(audio) != sound or length + .35 < sum(s for _, s in pieces):
        raise ValueError("Archivo incompleto")
    with result.open("rb") as file:
        os.fsync(file.fileno())
    # Both files are on the same volume. Link gives atomic no-replace semantics.
    try:
        os.link(result, target)
    except FileExistsError:
        raise
    except OSError:
        # FAT and some network volumes have no hard links. Reserve the name
        # exclusively, then replace just that empty placeholder on this volume.
        with target.open("xb"):
            pass
        try:
            os.replace(result, target)
        except OSError:
            target.unlink(missing_ok=True)
            raise


def interrupt(child):
    if child is not None and child.poll() is None:
        with contextlib.suppress(ProcessLookupError):
            child.send_signal(signal.SIGINT)


def reap(child):
    if child is None:
        return None
    try:
        return child.wait(9)
    except sp.TimeoutExpired:
        child.terminate()
        try:
            return child.wait(2)
        except sp.TimeoutExpired:
            child.kill()
            return child.wait()


class Session:
    def __init__(self, api, job):
        self.api = api
        self.job = job
        self.stopping = self.paused = False
        self.part = self.sound = None
        self.state = api.RT / "grabar.json"
        self.pieces = []
        self.directory = self.size = None
        self.total = self.started = 0.0
        self.failed = False

    def request(self, signum, _frame):
        if signum in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            self.stopping = True
        elif signum == signal.SIGUSR1:
            self.paused = True
        elif signum == signal.SIGUSR2:
            self.paused = False

    def publish(self, phase):
        info = {"pid": os.getpid(), "dest": str(self.target), "worker": True,
                "phase": phase, "audio": self.job["audio"], "mode": self.job["mode"],
                "elapsed": self.total, "start": self.started}
        self.api.save(self.state, json.dumps(info))
        self.api.recording_indicator(info)

    def start_part(self):
        job, api = self.job, self.api
        outputs = api.capture_outputs(api.hypr("monitors"), api.hypr("clients"))
        output = next((m for m in outputs if m["name"] == job["name"]), None)
        if not output:
            raise api.CaptureProblem("La pantalla seleccionada se desconectó.")
        frame = (output["width"], output["height"], output["scale"], output["x"], output["y"])
        if self.pieces and job["mode"] != "window" and frame != self.geometry:
            raise api.CaptureProblem("Cambió la pantalla. Se conservó la parte anterior.")
        self.geometry = frame
        sources = ["system", "mic"] if job["audio"] == "both" else [job["audio"]]
        devices = [api.audio_input(s) for s in sources if s != "off"]
        if not self.directory:
            self.directory = Path(tempfile.mkdtemp(prefix=".xiuh-video-", dir=self.target.parent))
        index = len(self.pieces)
        self.media = self.directory / f"{index}.mkv"
        self.audio = self.directory / f"{index}.flac"
        args = api.recording_args(job["mode"], output, job["rect"], job["window"], "", str(self.media))
        if job["mode"] == "window" and self.size:
            args.append(f"{self.size[0]}x{self.size[1]}")
        self.publish("starting")
        time.sleep(.12)  # selector and any old notification must be gone
        if self.stopping:
            return
        self.started = time.monotonic()
        try:
            self.part = api.spawn(*args)
            if devices:
                self.sound = api.spawn(*audio_args(devices, self.audio))
            time.sleep(.28)
            if self.part.poll() is not None or (self.sound and self.sound.poll() is not None):
                raise api.CaptureProblem("No se pudo iniciar. Revisa la selección y las fuentes de audio.")
        except BaseException:
            self.finish_part()
            raise
        self.publish("recording")

    def finish_part(self):
        if self.part is None:
            return
        self.total += max(0, time.monotonic() - self.started)
        self.started = 0
        interrupt(self.sound)
        interrupt(self.part)
        rc = reap(self.part)
        audio_rc = reap(self.sound)
        self.part = self.sound = None
        if rc not in (0, 130, -signal.SIGINT) or audio_rc not in (None, 0, 130, 255, -signal.SIGINT):
            self.failed = True
        try:
            size, duration, _ = inspect(self.media)
            if self.size and self.size != size:
                raise ValueError("Cambio de dimensiones")
            if self.job["audio"] != "off" and (not self.audio.exists() or self.audio.stat().st_size < 16):
                raise ValueError("Falta audio")
            self.size = size
            self.pieces.append((len(self.pieces), duration))
            self.total = sum(d for _, d in self.pieces)
        except (OSError, ValueError, KeyError, sp.SubprocessError):
            self.failed = True

    def run(self, lock_fd):
        api = self.api
        if lock_fd < 3 or not os.path.samefile(lock_fd, api.RT / "grabar.lock"):
            raise ValueError("Invalid recording lock")
        for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP, signal.SIGUSR1, signal.SIGUSR2):
            signal.signal(sig, self.request)
        problem = ""
        saved = False
        try:
            with os.fdopen(lock_fd, "a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                if api.active_recording():
                    return
                self.target = api.folder("VIDEOS", "Grabaciones").with_suffix(".mp4")
                self.start_part()
            next_check = 0
            while not self.stopping and not self.failed:
                # A paused recording has no encoder left to detect a logout.
                if time.monotonic() >= next_check:
                    if not api.compositor_alive():
                        break
                    next_check = time.monotonic() + 1
                if self.paused and self.part:
                    self.publish("pausing")
                    self.finish_part()
                    if not self.failed:
                        self.publish("paused")
                elif not self.paused and not self.part:
                    self.start_part()
                elif (self.part and self.part.poll() is not None) or (self.sound and self.sound.poll() is not None):
                    break
                # No mic, encoder or video polling while paused.
                time.sleep(.06 if self.part else .11)
        except (OSError, RuntimeError, ValueError, sp.SubprocessError, KeyError, IndexError) as exc:
            problem = str(exc) if isinstance(exc, api.CaptureProblem) else "No se pudo continuar la grabación."
        finally:
            if self.directory:
                try:
                    self.finish_part()
                    if self.pieces:
                        self.publish("saving")
                        finalize(self.directory, self.target, self.pieces, self.job["audio"] != "off")
                        saved = True
                    if saved and not self.failed or not any(self.directory.iterdir()):
                        shutil.rmtree(self.directory)
                except (OSError, ValueError, sp.SubprocessError, KeyError):
                    self.failed = True
                finally:
                    with api.guard("grabar", True):
                        info = api.active_recording()
                        if info and info["pid"] == os.getpid():
                            self.state.unlink(missing_ok=True)
                            api.recording_indicator(False)
        if saved and not self.failed and not problem:
            api.notify("Grabación guardada", self.target.name)
        else:
            if self.directory and self.directory.is_dir():
                problem = "Se conservaron los fragmentos en Grabaciones/" + self.directory.name
            api.notify("Grabación interrumpida", problem or "Elige una ventana o una zona disponible.")
