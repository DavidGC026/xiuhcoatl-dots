"""Puente de una sola vez para migrar o deshacer la instalación del perfil 1.x.

Ningún módulo del escritorio ni el arranque importa este archivo.
"""

import json
import os
import signal
import time
from pathlib import Path

HOME = Path.home()
OLD = "serpantinum"
DAEMON = "/usr/bin/" + OLD + "d"
LEGACY = HOME / ".config" / OLD / "settings.json"
PROFILE = HOME / ".config/hypr/config"
PROFILE_NAMES = {
    k + ".lua" for k in ("autostart", "env", "monitors", "keybinds", "rules", "settings", "variables", "dvg")
} | {"keybinds.lua.save"}


def preferences():
    """Select only settings understood by the new shell. Never copy the network profile."""
    data = {}
    if LEGACY.exists() and os.getenv("XIUH_LAB") != "1":
        try:
            data = json.loads(LEGACY.read_bytes())
        except (OSError, ValueError):
            pass
    style = {
        "awake": data.get("idle", {}).get("manualInhibit") is True,
        "dnd": data.get("notifications", {}).get("dnd") is True,
        "autohide": data.get("bar", {}).get("autohide") is True,
        "clockStyle": "heraldico",
        "seconds": True,
        "dock": True,
        "workspaces": True,
        "wallpaper": "",
        "weather": True,
    }
    zone = None
    try:
        location = data["general"]["location"]
        lat, lon = round(float(location["latitude"]), 1), round(float(location["longitude"]), 1)
        if -90 <= lat <= 90 and -180 <= lon <= 180:
            zone = {"lat": lat, "lon": lon}
    except (ValueError, KeyError, TypeError):
        pass
    return style, zone


def same_session(p):
    wanted = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if not wanted:
        return False
    try:
        return ("HYPRLAND_INSTANCE_SIGNATURE=" + wanted).encode() in (p / "environ").read_bytes().split(b"\0")
    except OSError:
        return False


def processes():
    for p in Path("/proc").glob("[0-9]*"):
        try:
            if p.stat().st_uid != os.getuid():
                continue
            name = (p / "comm").read_text().strip()
            stat = (p / "stat").read_text().rsplit(")", 1)[1].split()
            yield int(p.name), int(stat[1]), int(stat[2]), name
        except (OSError, IndexError, ValueError):
            continue


def args(pid):
    try:
        return [os.fsdecode(v) for v in (Path("/proc") / str(pid) / "cmdline").read_bytes().split(b"\0") if v]
    except OSError:
        return []


def daemon():
    """Only the exact, same-user, same-compositor parent. Never use pattern kills."""
    if os.getenv("XIUH_LAB") == "1":
        return None
    for pid, _, _, name in processes():
        if name == "bash" and args(pid)[-2:] == [DAEMON, "start"] and same_session(Path("/proc") / str(pid)):
            return pid
    return None


def check_groups(pid):
    """The older daemon terminates its two child process groups on exit."""
    if not pid:
        return
    rows = list(processes())
    groups = {
        i
        for i, parent, group, name in rows
        if parent == pid and i == group and name in ("quickshell", OLD + "-cor", "bash")
    }
    shell = [
        i
        for i, _, group, name in rows
        if group in groups and name == "quickshell" and any(("/usr/share/" + OLD + "/") in s for s in args(i))
    ]
    if len(shell) != 1:
        raise RuntimeError("No se pudo identificar con certeza el panel anterior.")
    for i, _, group, name in rows:
        if group in groups and name not in {"quickshell", OLD + "-cor", "wl-paste", "bash", "sleep"}:
            raise RuntimeError("Otro proceso sigue conectado al grupo de la barra. No se ha cerrado.")
        if name == OLD + "-cor" and args(i)[1:3] == ["screentime", "track"] and group not in groups:
            raise RuntimeError("Se encontró otra sesión del escritorio anterior.")


def stop(pid):
    if not pid:
        return
    if daemon() != pid:
        raise RuntimeError("La sesión anterior cambió durante la instalación.")
    check_groups(pid)
    # Allow its own clean-up handler to close just its panel, audio and idle helpers.
    os.kill(pid, signal.SIGTERM)
    until = time.monotonic() + 7
    while time.monotonic() < until:
        if not args(pid):
            return
        time.sleep(0.12)
    raise RuntimeError("El panel anterior no terminó a tiempo.")


def can_archive():
    return (
        PROFILE.is_dir()
        and not PROFILE.is_symlink()
        and {p.name for p in PROFILE.iterdir()} == PROFILE_NAMES
        and all(p.is_file() and not p.is_symlink() for p in PROFILE.iterdir())
        and OLD in (PROFILE / "autostart.lua").read_text()
    )


def archive(backup):
    if can_archive():
        PROFILE.rename(backup / "modulos-anteriores")
        return True
    return False


def unarchive(backup):
    old = backup / "modulos-anteriores"
    if old.is_dir():
        if PROFILE.exists() or PROFILE.is_symlink():
            raise RuntimeError("La carpeta de módulos original tiene nuevos archivos.")
        PROFILE.parent.mkdir(parents=True, exist_ok=True)
        PROFILE.mkdir(mode=0o700)
        import shutil

        for p in old.iterdir():
            shutil.copy2(p, PROFILE / p.name)
