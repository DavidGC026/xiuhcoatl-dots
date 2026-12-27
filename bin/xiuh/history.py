"""Historial de capturas DVG. Cada acción vuelve a validar un token opaco."""

from __future__ import annotations

import contextlib
import hashlib
import json
import os
import re
import shutil
import signal
import stat
import subprocess as sp
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import NamedTuple

NAME = re.compile(r"DVG-([0-9]{8}-[0-9]{6})-[0-9]{1,6}(\.png|\.mp4)")
TOKEN = re.compile(r"[0-9a-f]{32}")
SECONDS = re.compile(r"[0-9]{1,6}(?:\.[0-9]{1,3})?")
PNG = b"\x89PNG\r\n\x1a\n"
FOLDERS = {
    "photo": ("PICTURES", "Capturas de pantalla", ".png"),
    "video": ("VIDEOS", "Grabaciones", ".mp4"),
}
TOOLS = ("ffmpeg", "ffprobe", "satty", "wl-copy", "gio")
MAX_ITEMS = 600
MIN_CLIP = 0.5
STALE = 3600
FFMPEG = ["ffmpeg", "-nostdin", "-v", "error", "-protocol_whitelist", "file"]


class Capture(NamedTuple):
    path: Path
    kind: str
    when: int
    size: int
    modified: int
    token: str


def run(args, error, *, timeout=8, stdout=sp.PIPE, **opts):
    """Sin shell. Los errores nunca incluyen rutas ni la salida del programa."""
    if "input" not in opts:
        opts.setdefault("stdin", sp.DEVNULL)
    try:
        return sp.run(args, check=True, timeout=timeout, stdout=stdout, stderr=sp.DEVNULL, **opts).stdout
    except FileNotFoundError:
        raise ValueError(f"Falta instalar {args[0]}") from None
    except (OSError, sp.SubprocessError):
        raise ValueError(error) from None


def launch(args, error):
    """Abre una aplicación independiente del panel y detecta fallos inmediatos."""
    try:
        child = sp.Popen(
            args, stdin=sp.DEVNULL, stdout=sp.DEVNULL, stderr=sp.DEVNULL, start_new_session=True
        )
        code = child.wait(0.7)
    except sp.TimeoutExpired:
        return
    except FileNotFoundError:
        raise ValueError(f"Falta instalar {args[0]}") from None
    except OSError:
        raise ValueError(error) from None
    if code:
        raise ValueError(error)


def folder(kind):
    xdg, name, _ = FOLDERS[kind]
    error = "No se pudo ubicar la carpeta de capturas"
    base = Path(os.fsdecode(run(["xdg-user-dir", xdg], error, timeout=3)).rstrip("\n"))
    if not base.is_absolute():
        raise ValueError(error)
    return base.resolve() / name


def active_recording():
    """Nombre del archivo que escribe el grabador, si su proceso sigue vivo."""
    runtime = Path(os.getenv("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
    session = Path(os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "sin-sesion").name
    try:
        item = json.loads((runtime / "xiuhcoatl" / session / "grabar.json").read_text())
        args = Path(f"/proc/{int(item['pid'])}/cmdline").read_bytes().split(b"\0")
        owned = os.fsencode(item["dest"]) in args or (item.get("worker") and b"record-worker" in args)
        return Path(item["dest"]).name if owned else ""
    except (OSError, KeyError, TypeError, ValueError):
        return ""


def captures(kinds=tuple(FOLDERS)):
    """Archivos regulares propios con nombre DVG, del más reciente al más antiguo."""
    recording, found = active_recording(), []
    for kind in kinds:
        place = folder(kind)
        if place.is_symlink():
            continue
        try:
            with os.scandir(place) as scan:
                entries = list(scan)
        except FileNotFoundError:
            continue
        except OSError:
            raise ValueError("No se puede leer la carpeta de capturas") from None
        for entry in entries:
            match = NAME.fullmatch(entry.name)
            if not match or match[2] != FOLDERS[kind][2] or entry.name == recording:
                continue
            try:
                when = int(datetime.strptime(match[1], "%Y%m%d-%H%M%S").timestamp() * 1000)
                info = entry.stat(follow_symlinks=False)
            except (OSError, OverflowError, ValueError):
                continue
            if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or not info.st_size:
                continue
            identity = repr((kind, entry.name, info.st_ino, info.st_size, info.st_mtime_ns))
            token = hashlib.blake2s(identity.encode(), digest_size=16).hexdigest()
            found.append(Capture(place / entry.name, kind, when, info.st_size, info.st_mtime_ns, token))
    return sorted(found, key=lambda item: (item.when, item.modified), reverse=True)


def genuine(item):
    try:
        with open(os.open(item.path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as handle:
            head = handle.read(12)
    except OSError:
        return False
    return head.startswith(PNG) if item.kind == "photo" else head[4:8] == b"ftyp"


def find(token):
    if isinstance(token, str) and TOKEN.fullmatch(token):
        for item in captures():
            if item.token == token and genuine(item):
                return item
    raise ValueError("La captura cambió o ya no está disponible. Actualiza el historial")


def resolve(token) -> Path:
    """Ruta absoluta validada para otros módulos."""
    return find(token).path


def cache_dir():
    base = Path(os.getenv("XDG_CACHE_HOME") or "")
    path = (base if base.is_absolute() else Path.home() / ".cache") / "xiuhcoatl" / "historial"
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    if path.is_symlink() or path.stat().st_uid != os.getuid():
        raise ValueError("La carpeta de miniaturas no es segura")
    path.chmod(0o700)
    return path


def prune(tokens):
    """Retira miniaturas huérfanas. Solo toca la caché propia."""
    with contextlib.suppress(OSError, ValueError):
        for file in cache_dir().iterdir():
            with contextlib.suppress(OSError):
                if (re.fullmatch(r"[0-9a-f]{32}-[0-9]+\.png", file.name)
                        and file.name[:32] not in tokens and file.lstat().st_mtime < time.time() - STALE):
                    file.unlink()


def listing(kind, limit):
    found = captures(tuple(FOLDERS) if kind == "all" else (kind,))
    if kind == "all":
        prune({item.token for item in found})
    items = []
    for item in found:
        if len(items) > limit:
            break
        if genuine(item):
            items.append(dict(token=item.token, kind=item.kind, when=item.when, size=item.size))
    return {
        "items": items[:limit],
        "more": len(items) > limit and limit < MAX_ITEMS,
        "missing": [tool for tool in TOOLS if not shutil.which(tool)],
    }


def duration(path):
    error = "El video está incompleto o dañado"
    raw = run(
        ["ffprobe", "-v", "error", "-protocol_whitelist", "file", "-f", "mp4",
         "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(path)], error,
    )
    try:
        value = float(raw.decode())
    except ValueError:
        value = 0
    if not 0 < value < 1_000_000:
        raise ValueError(error)
    return value


def frame(item, at=0.0):
    source = ["-f", "mp4", "-ss", f"{at:.3f}"] if item.kind == "video" else ["-f", "png_pipe"]
    return run(
        [*FFMPEG, "-threads", "2", *source, "-i", str(item.path), "-an", "-frames:v", "1",
         "-vf", "scale=480:270:force_original_aspect_ratio=decrease",
         "-c:v", "png", "-f", "image2pipe", "pipe:1"],
        "No se pudo crear la miniatura", timeout=20,
    )


def thumb(item):
    cache = cache_dir()
    ready = next(cache.glob(item.token + "-*.png"), None)
    if ready is None:
        seconds = duration(item.path) if item.kind == "video" else 0
        data = frame(item, min(1, seconds / 3))
        if not data and seconds:  # Una pantalla inmóvil puede tener un solo cuadro inicial.
            data = frame(item)
        if not data.startswith(PNG):
            raise ValueError("No se pudo crear la miniatura")
        # La duración viaja en el nombre y evita repetir ffprobe.
        ready = cache / f"{item.token}-{round(seconds * 1000)}.png"
        with tempfile.NamedTemporaryFile(dir=cache, delete=False) as temp:
            temp.write(data)
        os.replace(temp.name, ready)
    return {"image": ready.as_uri(), "duration": int(ready.stem.split("-")[1]) / 1000}


def fresh(place, suffix):
    while True:
        serial = time.time_ns() // 1000 % 1_000_000
        path = place / f"DVG-{time.strftime('%Y%m%d-%H%M%S')}-{serial}{suffix}"
        if not os.path.lexists(path):
            return path


def show_folder(item):
    """Prefiere Tanatl si está instalado y si no usa el gestor predeterminado."""
    data = os.getenv("XDG_DATA_HOME") or str(Path.home() / ".local/share")
    system = os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    command = ["gio", "open"]
    for base in [data, *system.split(":")]:
        found = Path(base) / "applications/com.dvguzman.tanatl.desktop"
        if base and found.is_file():
            command = ["gio", "launch", str(found)]
            break
    launch([*command, str(item.path.parent)], "No se pudo abrir la carpeta")


def edit(item):
    if item.kind != "photo":
        raise ValueError("Satty solo edita fotos")
    # Satty interpreta los signos de porcentaje como formato de fecha.
    target = str(fresh(item.path.parent, ".png")).replace("%", "%%")
    launch(["satty", "--filename", str(item.path), "--output-filename", target], "No se pudo abrir Satty")


def copy(item):
    # wl-copy deja un proceso sirviendo la selección, por eso no se captura su salida.
    error = "No se pudo copiar al portapapeles"
    if item.kind == "photo":
        with item.path.open("rb") as image:
            run(["wl-copy", "--type", "image/png"], error, stdin=image, stdout=sp.DEVNULL)
    else:
        uri = (item.path.as_uri() + "\r\n").encode()
        run(["wl-copy", "--type", "text/uri-list"], error, input=uri, stdout=sp.DEVNULL)


def trash(item):
    error = "No se pudo enviar a la papelera. La captura sigue en su carpeta"
    run(["gio", "trash", str(item.path)], error, timeout=15)
    if os.path.lexists(item.path):
        raise ValueError(error)
    with contextlib.suppress(OSError, ValueError):
        for file in cache_dir().glob(item.token + "-*.png"):
            file.unlink()


def trim(item, start, end):
    if item.kind != "video":
        raise ValueError("Solo se pueden recortar videos")
    if not SECONDS.fullmatch(start) or not SECONDS.fullmatch(end):
        raise ValueError("Escribe tiempos válidos")
    first, last = float(start), float(end)
    if not first < last <= duration(item.path) + 0.05:
        raise ValueError("El recorte debe quedar dentro del video")
    if last - first < MIN_CLIP - 0.001:
        raise ValueError("El recorte debe durar al menos medio segundo")
    place = item.path.parent
    for old in place.glob(".dvg-recorte-*.part"):
        with contextlib.suppress(OSError):
            if old.lstat().st_mtime < time.time() - STALE:
                old.unlink()

    def cancel(*_):
        raise SystemExit(143)

    # Al cerrar el panel se detiene FFmpeg y se retira el archivo parcial.
    previous, part = signal.signal(signal.SIGTERM, cancel), None
    try:
        handle, name = tempfile.mkstemp(prefix=".dvg-recorte-", suffix=".part", dir=place)
        part = Path(name)
        os.close(handle)
        run(
            [*FFMPEG, "-f", "mp4", "-ss", start, "-i", str(item.path), "-t", f"{last - first:.3f}",
             "-map", "0:v:0", "-map", "0:a?", "-map_metadata", "-1",
             "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p",
             "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-f", "mp4", "-y", str(part)],
            "No se pudo recortar el video. El original sigue intacto", timeout=max(900, (last - first) * 4),
        )
        duration(part)
        target = fresh(place, ".mp4")
        target.open("xb").close()  # Reserva el nombre sin sobrescribir otra captura.
        try:
            os.replace(part, target)
        except OSError:
            target.unlink()
            raise
    finally:
        if part:
            part.unlink(missing_ok=True)
        signal.signal(signal.SIGTERM, previous)


ACTIONS = {
    "open": lambda item: launch(["gio", "open", str(item.path)], "No se pudo abrir la captura"),
    "folder": show_folder,
    "edit": edit,
    "copy": copy,
    "trash": trash,
}


def handle(args: list[str]) -> dict:
    try:
        match args:
            case ["list"]:
                return listing("all", 12)
            case ["list", ("all" | "photo" | "video") as kind, limit] if re.fullmatch("[0-9]{1,4}", limit):
                return listing(kind, max(1, min(int(limit), MAX_ITEMS)))
            case ["thumb", token]:
                return thumb(find(token))
            case ["trim", token, start, end]:
                trim(find(token), start, end)
            case [action, token] if action in ACTIONS:
                item = find(token)
                if os.getenv("XIUH_LAB") == "1":
                    raise ValueError("Esta acción está desactivada en el modo de pruebas")
                ACTIONS[action](item)
            case _:
                raise ValueError("Acción no disponible")
    except OSError:
        raise ValueError("No se pudo completar la acción. Revisa permisos y espacio libre") from None
    return {"done": True}
