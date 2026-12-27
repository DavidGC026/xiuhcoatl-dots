# SPDX-License-Identifier: GPL-3.0-or-later
"""Transactional Hyprland monitor layouts with an independent rollback timer."""
import contextlib
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import secrets
import subprocess as sp
import sys
import tempfile
import time

HOME = Path.home()
CONFIG = Path(os.getenv("XDG_CONFIG_HOME", HOME / ".config")) / "xiuhcoatl"
PROFILES = CONFIG / "pantallas.json"
RUNTIME = (Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "xiuhcoatl"
           / Path(os.getenv("HYPRLAND_INSTANCE_SIGNATURE", "sin-sesion")).name)
PENDING = RUNTIME / "pantallas.json"
NAME = re.compile(r"[A-Za-z0-9_.:-]{1,80}")
MODE = re.compile(r"([1-9][0-9]{1,4})x([1-9][0-9]{1,4})@([0-9]{1,4}(?:\.[0-9]{1,5})?)")
SIDES = ("right", "left", "top", "bottom", "mirror", "keep")
TIMEOUT = 20


def _read(path):
    try:
        obj = json.loads(path.read_text())
        return obj if isinstance(obj, dict) else {}
    except (OSError, ValueError):
        return {}


def _write(path, data):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as f:
        json.dump(data, f)
        f.flush()
        os.fsync(f.fileno())
    os.replace(f.name, path)


def _monitors():
    data = json.loads(sp.check_output(["hyprctl", "-j", "monitors", "all"], timeout=4, stderr=sp.DEVNULL))
    return [d for d in data if not d.get("disabled") and NAME.fullmatch(d["name"])]


def topology(monitors):
    # Distinguish two physical monitors on the same output, without storing serial numbers.
    key = sorted((m["name"], m.get("make", ""), m.get("model", "")) for m in monitors)
    return hashlib.sha256(json.dumps(key).encode()).hexdigest()[:24]


def modes(monitor):
    current = f"{monitor['width']}x{monitor['height']}@{monitor['refreshRate']:.2f}"
    return list(dict.fromkeys([current] + [item.removesuffix("Hz") for item in monitor.get("availableModes", [])
                  if MODE.fullmatch(item.removesuffix("Hz"))]))


def layout(monitors):
    names = {str(m["id"]): m["name"] for m in monitors}
    result = {}
    for m in monitors:
        mirror = str(m.get("mirrorOf", "none"))
        result[m["name"]] = dict(mode=modes(m)[0], scale=float(m["scale"]), transform=int(m["transform"]),
                                  x=int(m["x"]), y=int(m["y"]), mirror=names.get(mirror, mirror if mirror in names.values() else ""))
    return result


def size(row):
    match = MODE.fullmatch(row["mode"])
    if not match or not .25 <= row["scale"] <= 6:
        raise ValueError("Resolución o escala fuera de rango.")
    w, h = round(int(match[1]) / row["scale"]), round(int(match[2]) / row["scale"])
    return (h, w) if row["transform"] % 2 else (w, h)


def _validate(rows):
    if not rows or len(rows) > 32:
        raise ValueError("No hay pantallas activas.")
    for name, row in rows.items():
        if (not NAME.fullmatch(name) or not MODE.fullmatch(row["mode"])
            or any(type(row[k]) is not int or abs(row[k]) > 65535 for k in ("x", "y"))
            or type(row["transform"]) is not int or not 0 <= row["transform"] < 8
            or type(row["scale"]) not in (float, int) or not .25 <= row["scale"] <= 6):
            raise ValueError("Configuración de pantalla no válida.")
        mirror = row["mirror"]
        if mirror and (mirror not in rows or mirror == name or rows[mirror]["mirror"]):
            raise ValueError("Elige otra pantalla de origen para duplicar.")


def legal_scales(mode):
    match = MODE.fullmatch(mode)
    if not match:
        return []
    # Non-integral logical sizes are rejected by the compositor.
    return [n / 100 for n in (75, 100, 110, 120, 125, 133.33333333, 150, 160, 175, 200, 225, 250, 300)
            if all(int(match[d])*100/n >= minimum and
                   math.isclose(int(match[d])*100/n, round(int(match[d])*100/n), abs_tol=1e-5)
                   for d, minimum in ((1, 600), (2, 380)))]


def plan(monitors, name, mode, scale, side, ref):
    rows = layout(monitors)
    device = next((m for m in monitors if m["name"] == name), None)
    if not device or mode not in modes(device) or side not in SIDES:
        raise ValueError("Cambió la lista de pantallas. Actualízala y vuelve a elegir.")
    row = rows[name]
    scale = float(scale)
    if scale not in legal_scales(mode) and not (row["mode"] == mode and row["scale"] == scale):
        raise ValueError("Elige una escala compatible con la resolución.")
    oldw, oldh = size(row)
    row.update(mode=mode, scale=scale)
    w, h = size(row)
    if side != "keep":
        if ref not in rows or ref == name or rows[ref]["mirror"]:
            raise ValueError("Elige una pantalla de referencia independiente.")
        anchor = rows[ref]
        aw, ah = size(anchor)
        dx, dy = {"right": (aw, 0), "left": (-w, 0), "top": (0, -h),
                  "bottom": (0, ah), "mirror": (0, 0)}[side]
        row.update(x=anchor["x"] + dx, y=anchor["y"] + dy, mirror=ref if side == "mirror" else "")
    elif not row["mirror"]:
        # Preserve adjacent edges when the main screen changes its logical size.
        for other in rows.values():
            if other is row or other["mirror"]:
                continue
            if other["x"] >= row["x"] + oldw:
                other["x"] += w - oldw
            if other["y"] >= row["y"] + oldh:
                other["y"] += h - oldh
    _validate(rows)
    screens = [m for m in rows.values() if not m["mirror"]]
    for i, a in enumerate(screens):
        aw, ah = size(a)
        for b in screens[i+1:]:
            bw, bh = size(b)
            if a["x"] < b["x"]+bw and b["x"] < a["x"]+aw and a["y"] < b["y"]+bh and b["y"] < a["y"]+ah:
                raise ValueError("Hay dos pantallas superpuestas. Elige otro lado.")
    return rows


def command(rows):
    _validate(rows)
    parts = []
    for name, r in sorted(rows.items(), key=lambda pair: bool(pair[1]["mirror"])):
        # Only validated hardware IDs, numeric values and enumerated modes.
        parts.append('hl.monitor({output="%s",mode="%s",position="%dx%d",scale=%.8g,transform=%d,mirror="%s"})'
                     % (name, r["mode"], r["x"], r["y"], r["scale"], r["transform"], r["mirror"]))
    return ";".join(parts)


def _matches(actual, target):
    if actual.keys() != target.keys():
        return False
    for name, row in target.items():
        live = actual[name]
        if live["mirror"] != row["mirror"]:
            return False
        if not row["mirror"] and (row["x"], row["y"]) != (live["x"], live["y"]):
            return False
        if (not math.isclose(row["scale"], live["scale"], abs_tol=.001)
                or row["transform"] != live["transform"]
                or row["mode"].split("@")[0] != live["mode"].split("@")[0]
                or abs(float(row["mode"].split("@")[1]) - float(live["mode"].split("@")[1])) > .12):
            return False
    return True


def apply(rows):
    reply = sp.check_output(["hyprctl", "eval", command(rows)], text=True, timeout=6, stderr=sp.DEVNULL)
    if reply.strip() == "ok":
        for _ in range(14):
            time.sleep(.105)
            if _matches(layout(_monitors()), rows):
                return
    raise ValueError("Hyprland no pudo aplicar esta combinación.")


def rollback(pending):
    try:
        if topology(_monitors()) == pending["topology"]:
            apply(pending["before"])
        else:
            raise ValueError("Cambió la conexión.")
    except (sp.SubprocessError, ValueError, OSError, KeyError, TypeError):
        sp.run(["hyprctl", "reload"], capture_output=True, timeout=8)
    PENDING.unlink(missing_ok=True)


def status():
    devices = _monitors()
    rows = layout(devices)
    for m in devices:
        row = rows[m["name"]]
        row.update(name=m["name"], title=(m.get("model") or m["name"])[:65],
                   choices=[{"mode": mode, "scales": legal_scales(mode)} for mode in modes(m)])
    pending = _read(PENDING)
    return {"screens": list(rows.values()), "token": pending.get("token", ""),
            "remaining": max(0, pending.get("until", 0) - time.monotonic()),
            "saved": topology(devices) in _read(PROFILES)}


def _try(args):
    if PENDING.exists():
        raise ValueError("Confirma o revierte la prueba en curso.")
    monitors = _monitors()
    after = plan(monitors, *args)
    token = secrets.token_hex(12)
    pending = dict(token=token, until=time.monotonic()+TIMEOUT, before=layout(monitors),
                   after=after, topology=topology(monitors))
    _write(PENDING, pending)
    try:
        sp.Popen([sys.executable, str(Path(sys.argv[0]).resolve()), "displays", "_watch", token],
                 stdin=sp.DEVNULL, stdout=sp.DEVNULL, stderr=sp.DEVNULL, start_new_session=True)
        apply(after)
    except BaseException:
        rollback(pending)
        raise


def _settle(action, token):
    pending = _read(PENDING)
    if not pending or pending["token"] != token:
        return
    if action != "confirm" or time.monotonic() >= pending["until"]:
        rollback(pending)
        return
    devices = _monitors()
    if topology(devices) != pending["topology"] or not _matches(layout(devices), pending["after"]):
        rollback(pending)
        raise ValueError("Cambió la configuración. Se canceló la prueba.")
    saved = _read(PROFILES)
    saved[pending["topology"]] = pending["after"]
    _write(PROFILES, saved)
    PENDING.unlink(missing_ok=True)


def restore():
    if PENDING.exists() or not PROFILES.exists():
        return
    devices = _monitors()
    saved = _read(PROFILES).get(topology(devices))
    if not saved or set(saved) != {m["name"] for m in devices}:
        return
    for d in devices:
        if saved[d["name"]]["mode"] not in modes(d):
            return
    original = layout(devices)
    if not _matches(original, saved):
        try:
            apply(saved)
        except (OSError, sp.SubprocessError, ValueError):
            apply(original)


@contextlib.contextmanager
def lock():
    with (RUNTIME / "pantallas.lock").open("a") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield


def handle(args, *, recording=False):
    if len(args) == 2 and args[0] == "_watch":
        while True:
            pending = _read(PENDING)
            if pending.get("token") != args[1]:
                return {}
            left = pending["until"] - time.monotonic()
            if left <= 0:
                with lock():
                    _settle("cancel", args[1])
                return {}
            time.sleep(min(.5, left))
    with lock():
        match args:
            case ["status"]:
                pass
            case ["try", name, mode, scale, side, ref]:
                if recording:
                    raise ValueError("Termina la grabación antes de cambiar la pantalla.")
                _try([name, mode, scale, side, ref])
            case ["confirm" | "cancel", token]:
                _settle(args[0], token)
            case ["restore"]:
                if not recording:
                    restore()
                return {}
            case _:
                raise ValueError("Acción de pantalla desconocida.")
        return status()
