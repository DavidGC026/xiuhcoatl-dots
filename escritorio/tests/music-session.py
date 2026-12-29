# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise the installed panel, MPRIS and the native protocol on a private bus."""

import json
import os
import runpy
import socket
import subprocess
import sys
import time
from pathlib import Path

root = Path(os.environ["XDG_RUNTIME_DIR"])
if not (
    os.getenv("XIUH_TEST_PRIVATE") == os.getenv("XIUH_LAB") == "1"
    and os.getenv("DBUS_SYSTEM_BUS_ADDRESS") == "unix:path=/nonexistent"
    and os.getenv("DBUS_SESSION_BUS_ADDRESS")
    and root.match("/tmp/xiuh.??????")
    and Path.home() == root / "perfil"
):
    raise SystemExit("Solo se ejecuta dentro de tests/sesion.sh.")

base = Path(__file__).resolve().parent
peer = socket.socket(socket.AF_UNIX)
peer.settimeout(0.15)
peer.connect(str(root / "xiuhcoatl" / os.environ["HYPRLAND_INSTANCE_SIGNATURE"] / "music"))
queue = b""
sessions = []


def start(name):
    args = [sys.executable, "-B", str(base / "music-player.py"), name]
    if name == "dvg_prueba":
        args.append(str(base.parent / "fondos" / "castillo.png"))
    sessions.append(subprocess.Popen(args))


def send(action, **details):
    peer.sendall((json.dumps(dict(action=action, **details)) + "\n").encode())


def receive(condition, description):
    global queue
    end = time.monotonic() + 4
    while time.monotonic() < end:
        while b"\n" in queue:
            raw, queue = queue.split(b"\n", 1)
            msg = json.loads(raw)
            if condition(msg):
                return msg
        try:
            chunk = peer.recv(16384)
            if not chunk:
                raise AssertionError("El panel cerró la conexión.")
            queue += chunk
        except TimeoutError:
            pass
    raise AssertionError(description)


def native(msg):
    return ".dvg_prueba#" in msg.get("key", "")


def check_capture(song):
    # Exercise the same IPC notifications produced by the recording worker.
    ctl = runpy.run_path(str(Path.home() / ".local/bin/xiuhcoatl"))["ctl"]
    prefs = Path.home() / ".config/xiuhcoatl/preferencias.json"
    # JsonAdapter keeps in-memory values for omitted keys. A fresh profile
    # can omit all three, so write their defaults explicitly when restoring.
    original = {"privacy": True, "musicInRecordings": False, "orbSignals": True}
    original.update(json.loads(prefs.read_bytes()))

    def save(payload):
        temp = prefs.with_suffix(".test")
        temp.write_text(json.dumps(payload))
        temp.replace(prefs)

    try:
        ctl("capture", '{"phase":"starting","audio":"off"}')
        hidden = receive(lambda m: m.get("enabled") is False, "Privacidad inicial de la pista")
        assert hidden == {"enabled": False}
        options = dict(original, musicInRecordings=True, privacy=True)
        save(options)
        for phase in ("recording", "paused", "recording"):
            ctl("capture", json.dumps({"phase": phase, "audio": "off"}))
            state = receive(
                lambda m, expected=phase: m.get("capture") == expected, "Música al grabar o pausar"
            )
            assert state["playing"] and state["key"] == song["key"]
            assert state["title"] == song["title"] and state["art"] == song["art"]
            assert json.loads(ctl("indicators"))["quiet"]
        # Opting out must hide the track even with notification privacy and
        # orb alerts both disabled.
        options.update(musicInRecordings=False, privacy=False, orbSignals=False)
        save(options)
        hidden = receive(lambda m: m.get("enabled") is False, "Ocultar al grabar sin señales")
        assert hidden == {"enabled": False}
    finally:
        save(original)
        ctl("capture", "{}")
    receive(lambda m: native(m) and m.get("capture") == "", "Regreso a la pista al guardar")
    print("La música se conserva al grabar y pausar. La privacidad de avisos sigue independiente.")


try:
    send("watch", visible=True, motion=False)
    receive(lambda m: m.get("enabled") and "key" not in m, "Reposo sin reproductor")
    start("dvg_prueba")
    song = receive(
        lambda m: native(m) and m.get("playing") and m.get("seek") and m.get("art"),
        "Faltó la portada de la canción",
    )
    assert song["duration"] == 224 and song["art"].startswith("file:///")
    check_capture(song)
    send("toggle", key=song["key"])
    receive(lambda m: native(m) and not m["playing"], "Pausa")
    send("seek", key=song["key"], fraction=0.5)
    receive(lambda m: abs(m.get("position", -1) - 112) < 0.5, "Posición a la mitad")
    send("next", key=song["key"])
    second = receive(
        lambda m: native(m) and m["key"] != song["key"] and not m.get("art"),
        "La portada anterior debe desaparecer",
    )
    send("seek", key=song["key"], fraction=0.9)
    send("previous", key=second["key"])
    receive(lambda m: native(m) and m["key"] != second["key"] and m.get("art"), "Anterior")
    events = (root / "dvg_prueba.events").read_text().splitlines()
    assert [e for e in events if e.startswith("Seek ")] == ["Seek 112000000"], events
    start("radio")
    radio = receive(lambda m: ".radio#" in m.get("key", "") and m["playing"], "Selección automática")
    assert not radio["duration"] and not radio["seek"] and not radio["next"]
    subprocess.run(["xiuhcoatl", "orbit", "listening"], check=True)
    receive(lambda m: "enabled" in m and not m.get("key"), "La esfera debe ceder el espacio a Jarvis")
    subprocess.run(["xiuhcoatl", "orbit", "idle"], check=True)
    receive(lambda m: m.get("key") == radio["key"], "Regreso a música")
    print(
        "MPRIS, portada, pausa, posición, pistas, emisora, controles y prioridad de Jarvis correctos."
    )
finally:
    for process in sessions:
        process.terminate()
        process.wait(timeout=4)
    send("watch", visible=False, motion=False)
    peer.close()
