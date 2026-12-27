"""Batería, corriente y perfiles de energía del equipo."""
import os
import re
import shutil
import subprocess
from pathlib import Path

SUPPLY = Path("/sys/class/power_supply")
PROFILES = ("power-saver", "balanced", "performance")
STATES = {"Charging": "charging", "Discharging": "discharging", "Not charging": "plugged", "Full": "full"}
REASONS = {
    "lap-detected": "uso sobre las piernas",
    "high-operating-temperature": "temperatura alta",
}
MAX_MINUTES = 72 * 60


def _text(node, name):
    try:
        return (node / name).read_text(errors="replace").strip()
    except OSError:
        return ""


def _num(node, name):
    try:
        return int(_text(node, name))
    except ValueError:
        return None


def _percent(part, whole):
    return None if part is None or not whole else min(100, int(part / whole * 100 + .5))


def _health(full, design):
    # Más de 150 % delata unidades o datos de fábrica incorrectos.
    return None if not full or not design or full / design > 1.5 else _percent(full, design)


def _pack(node):
    """Lee un acumulador. El kernel entrega µWh, µAh, µV, µA y µW."""
    live = max(0, _num(node, "voltage_now") or 0) / 1e6
    volts = max(0, _num(node, "voltage_min_design") or 0) / 1e6 or live
    amps = abs(_num(node, "current_now") or 0) / 1e6
    watts = abs(_num(node, "power_now") or 0) / 1e6 or amps * (live or volts)
    watts = watts if .05 <= watts <= 500 else None
    now = full = design = None
    rate, scaled = watts, True
    for kind in ("energy", "charge"):
        raw = [_num(node, f"{kind}_{part}") for part in ("now", "full", "full_design")]
        if not any(value and value > 0 for value in raw[1:]):
            continue
        # Sin voltaje las proporciones y el tiempo siguen siendo válidos, los Wh no.
        factor = 1e-6 if kind == "energy" else (volts or 1) / 1e6
        now = None if raw[0] is None else max(0, raw[0]) * factor
        full, design = (value * factor if value and value > 0 else None for value in raw[1:])
        if kind == "charge":
            scaled = volts > 0
            rate = amps * (volts or 1) if amps >= .005 else watts
        break
    level = _num(node, "capacity")
    if level is None or not 0 <= level <= 100:
        level = _percent(now, full)
    if now is None and full and level is not None:
        now = full * level / 100
    cycles = _num(node, "cycle_count")
    limit = _num(node, "charge_control_end_threshold")
    return {
        "state": STATES.get(_text(node, "status"), "unknown"),
        "level": level, "now": now, "full": full, "design": design,
        "watts": watts, "rate": rate, "scaled": scaled,
        "health": _health(full, design),
        "cycles": cycles if cycles and cycles > 0 else None,
        "limit": limit if limit and 0 < limit < 100 else None,
    }


def _total(packs, key):
    values = [pack[key] for pack in packs]
    return sum(values) if values and None not in values else None


def _known(packs, key):
    return sum(pack[key] or 0 for pack in packs) or None


def _minutes(packs, state, rate):
    if not rate or _total(packs, "now") is None:
        return None
    if state == "discharging":
        amount = _total(packs, "now")
    elif state == "charging" and _total(packs, "full") is not None:
        amount = sum(max(0, p["full"] * (p["limit"] or 100) / 100 - p["now"]) for p in packs)
    else:
        return None
    minutes = int(amount / rate * 60 + .5)
    return minutes if 0 < minutes <= MAX_MINUTES else None


def _supplies():
    try:
        nodes = sorted(SUPPLY.iterdir())
    except OSError:
        nodes = []
    # Scope Device corresponde a ratones, audífonos y otros periféricos.
    nodes = [(node, _text(node, "type")) for node in nodes if _text(node, "scope") != "Device"]
    packs = [_pack(node) for node, kind in nodes if kind == "Battery" and _text(node, "present") != "0"]
    plugs = [_num(node, "online") for node, kind in nodes if kind.startswith(("Mains", "USB", "Wireless"))]
    plugs = [value for value in plugs if value is not None]
    return packs, any(value > 0 for value in plugs) if plugs else None


def _battery():
    packs, ac = _supplies()
    states = {pack["state"] for pack in packs}
    if not packs:
        state = "none"
    elif "charging" in states:
        state, ac = "charging", True
    elif "discharging" in states:
        state = "discharging"
    elif states == {"full"}:
        state = "full"
    elif ac or ac is None and "plugged" in states:
        state = "plugged"
    else:
        state = "unknown"

    scaled = all(pack["scaled"] for pack in packs)
    exact = scaled or len(packs) == 1
    full, design = _total(packs, "full"), _total(packs, "design")
    if len(packs) == 1:
        level = packs[0]["level"]
    else:
        level = _percent(_total(packs, "now"), full) if exact else None
        levels = [pack["level"] for pack in packs if pack["level"] is not None]
        if level is None and levels:
            level = int(sum(levels) / len(levels) + .5)
    flow = [pack for pack in packs if pack["state"] == state] or packs
    power = _known(flow, "watts")
    limits = {pack["limit"] for pack in packs}
    return {
        "battery": bool(packs), "ac": ac, "state": state, "level": level,
        "minutes": _minutes(packs, state, _known(flow, "rate")) if exact else None,
        "power": round(power, 1) if power else None,
        "health": _health(full, design) if exact else None,
        "full": round(full, 1) if full and scaled else None,
        "design": round(design, 1) if design and scaled else None,
        "limit": limits.pop() if len(limits) == 1 else None,
        "packs": [{"name": f"Batería {i}", **{key: pack[key] for key in ("level", "state", "health", "cycles")}}
                  for i, pack in enumerate(packs, 1)],
    }


def _ctl(*args):
    """Devuelve la salida de powerprofilesctl o None si no pudo completarse."""
    tool = shutil.which("powerprofilesctl")
    if not tool:
        return None
    try:
        done = subprocess.run([tool, *args], stdin=subprocess.DEVNULL, capture_output=True,
                              env={**os.environ, "LC_ALL": "C"}, text=True, errors="replace", timeout=3)
    except (OSError, subprocess.SubprocessError):
        return None
    return done.stdout if done.returncode == 0 else None


def _reason(detail):
    known = [REASONS[key] for key in re.split(r"[,\s]+", detail) if key in REASONS]
    return " y ".join(known)


def _profiles():
    if not shutil.which("powerprofilesctl"):
        return {"state": "missing", "active": "", "items": []}
    found, active, current = {}, "", None
    for line in (_ctl("list") or "").splitlines():
        if head := re.fullmatch(r"\s*(\*?)\s*([a-z][a-z-]*):\s*", line):
            current = head[2]
            found[current] = None
            active = current if head[1] else active
        elif current and (weak := re.match(r"\s*Degraded:\s*yes\b\s*\(?([^)]*)", line)):
            found[current] = _reason(weak[1])
    if not any(name in found for name in PROFILES):
        return {"state": "offline", "active": "", "items": []}
    return {
        "state": "ready",
        "active": active or (_ctl("get") or "").strip(),
        "items": [{"id": name, "available": name in found, "degraded": found.get(name) is not None,
                   "reason": found.get(name) or ""} for name in PROFILES],
    }


def _status():
    return {**_battery(), "profiles": _profiles()}


def _set(profile):
    if profile not in PROFILES:
        raise ValueError("Perfil de energía no reconocido")
    if os.environ.get("XIUH_LAB") == "1":
        raise ValueError("El modo de prueba no cambia perfiles")
    if not shutil.which("powerprofilesctl"):
        raise ValueError("Falta power-profiles-daemon para usar perfiles")
    if _ctl("set", profile) is None:
        raise ValueError("No se pudo cambiar el perfil")
    result = _status()
    if result["profiles"]["active"] != profile:
        raise ValueError("El sistema no aplicó el perfil")
    return result


def handle(args: list[str]) -> dict:
    match args:
        case ["status"]:
            return _status()
        case ["set", profile]:
            return _set(profile)
    raise ValueError("Petición de energía no válida")
