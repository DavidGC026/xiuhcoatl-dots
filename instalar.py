#!/usr/bin/env python3
"""Instalación reversible de los dots Xiuhcóatl para una sesión de Hyprland Lua."""

from __future__ import annotations

import argparse
import contextlib
import datetime
import fcntl
import hashlib
import json
import os
import shutil
import stat
import subprocess as sp
import sys
import tempfile
import time
from collections import Counter
from pathlib import Path

import migracion

os.umask(0o077)
SRC = Path(__file__).resolve().parent
HOME = Path.home()
HYPR = HOME / ".config/hypr"
ROOT = HYPR / "hyprland.lua"
CONF = HOME / ".config/xiuhcoatl"
ORBIT = HOME / ".local/bin/dvg-orbita"
CTL = HOME / ".local/bin/xiuhcoatl"
ENGINES = HOME / ".local/lib/xiuhcoatl"
MODULES = ENGINES / "xiuh"
QT = Path("/usr/lib/libQt6Core.so.6").resolve().name.removeprefix("libQt6Core.so.")
ENGINE = ENGINES / ("quickshell-qt" + QT)
STATE = HOME / ".local/state/xiuhcoatl"
STATUS = STATE / "instalacion.json"
OLDSTATE = HOME / ".local/state/dvg-orbita/instalacion.json"
LAB = os.getenv("XIUH_LAB") == "1"
CMAKE = "/usr/bin/cmake" if Path("/usr/bin/cmake").is_file() else "cmake"
POLKIT = "hyprpolkitagent.service"
AUTH = CONF / "autenticacion"
AUTH_UNIT = HOME / ".config/systemd/user" / (POLKIT + ".d") / "50-xiuhcoatl.conf"
AUTH_FILES = (
    AUTH / "hypr/hyprtoolkit.conf",
    AUTH / "hyprpolkitagent/hyprpolkitagent.conf",
    AUTH_UNIT,
)
OLD_ROOT = "e409eb70081d4562ad907ba2ac83fee07d5e38677d4bc80cb3bcef0f6badeb26"
WALLS = {
    HOME / ".local/share/dvg-os/fondos" / f"dvg-{name}.png": SRC / "fondos" / f"{name}.png"
    for name in ("taberna", "castillo")
}


def run(args, *, check=True, timeout=8, env=None):
    return sp.run(args, check=check, timeout=timeout, env=env, capture_output=True, text=True)


def read(args, **opts):
    return run(args, **opts).stdout.strip()


def require(condition, why):
    if not condition:
        raise RuntimeError(why)


def write(path, body, mode=0o600):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    require(not path.is_symlink(), "Destino enlazado. Se conservó " + str(path))
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        tmp = Path(f.name)
        f.write(body)
        os.fchmod(f.fileno(), mode)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def write_json(path, obj):
    write(path, (json.dumps(obj, ensure_ascii=False, indent=2) + "\n").encode())


def queue_welcome(state):
    """First activation only. Keep the user's receipt separate from the managed files."""
    marker = state / "bienvenida"
    if not os.path.lexists(marker):
        write(marker, b"pendiente\n")


def fingerprint(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def relative(path):
    return str(path.relative_to(HOME))


def safe_path(key):
    path = HOME / key
    require(
        not Path(key).is_absolute()
        and ".." not in Path(key).parts
        and (
            path in {ROOT, ORBIT, CTL, STATUS, AUTH_UNIT} or path in WALLS
            or (path.parent == ENGINES and path.name.startswith("quickshell-qt6."))
            or (path.parent == MODULES and path.suffix == ".py")
            or path.is_relative_to(CONF)
            or path.is_relative_to(HYPR / "xiuhcoatl")
        ),
        "Ruta inesperada en el inventario.",
    )
    require(
        not path.is_symlink() and path.parent.resolve().is_relative_to(HOME.resolve()),
        "Ruta fuera del perfil. Se conservó " + key,
    )
    return path


def verify(directory, entry):
    with tempfile.TemporaryDirectory(prefix="xiu-", dir="/tmp") as temp:
        target = Path(temp) / ".config/hypr/hyprland.lua"
        target.parent.mkdir(parents=True)
        shutil.copytree(directory, target.parent / "xiuhcoatl")
        shutil.copyfile(entry, target)
        if shutil.which("luac"):
            for p in [target, *(target.parent / "xiuhcoatl").glob("*.lua")]:
                run(["luac", "-p", p])
        env = dict(
            HOME=temp,
            USER=os.getenv("USER", HOME.name),
            PATH="/usr/bin:/bin",
            XDG_CONFIG_HOME=str(target.parents[1]),
            XDG_RUNTIME_DIR=temp,
            HYPRLAND_NO_SD_NOTIFY="1",
            HYPRLAND_NO_SD_VARS="1",
            HYPRLAND_NO_DBUS="1",
        )
        p = run(["Hyprland", "--verify-config", "--config", str(target)], check=False, timeout=25, env=env)
        require(
            p.returncode == 0 and "config ok" in (p.stdout + p.stderr).lower(),
            "Configuración rechazada por Hyprland.\n" + (p.stdout + p.stderr)[-880:],
        )


def hypr(what):
    return json.loads(read(["hyprctl", "-j", what]))


def errors():
    return [str(e) for e in hypr("configerrors") if str(e).strip()]


def layer_set():
    entries = {}

    def collect(node):
        if isinstance(node, dict):
            if "namespace" in node:
                entries.setdefault(node["namespace"], set()).add(node.get("pid"))
            for v in node.values():
                collect(v)
        if isinstance(node, list):
            for v in node:
                collect(v)

    collect(hypr("layers"))
    return entries


def bindings():
    return Counter(
        (v["key"], v["modmask"], v.get("keycode", 0), v.get("release", False)) for v in hypr("binds")
    )


def active(unit):
    return not LAB and run(["systemctl", "--user", "is-active", "--quiet", unit], check=False).returncode == 0


def notification_owner():
    result = read(
        [
            "busctl",
            "--user",
            "call",
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            "GetConnectionUnixProcessID",
            "s",
            "org.freedesktop.Notifications",
        ],
        check=False,
    )
    return int(result[2:]) if result.startswith("u ") else -1


def dispatch(command):
    result = read(["hyprctl", "dispatch", "hl.dsp.exec_cmd([[" + command + "]])"])
    require(result.strip() == "ok", "Hyprland no aceptó el comando de sesión.")


def preflight():
    require(os.getuid() != 0, "Ejecuta como tu usuario de escritorio.")
    for name, assumed in (("XDG_CONFIG_HOME", HOME / ".config"), ("XDG_STATE_HOME", HOME / ".local/state")):
        require(Path(os.environ.get(name, assumed)) == assumed, "Este perfil usa otra ruta para " + name)
    deps = (
        "Hyprland hyprctl qs python3 wl-paste wl-copy gtk-launch cliphist grim slurp playerctl wpctl".split()
    )
    if not LAB:
        deps += (
            "loginctl busctl hyprlock hypridle systemctl xdg-user-dir kitty satty wf-recorder magick ffmpeg ffprobe pactl gio".split()
        )
        require(Path("/usr/lib/systemd/user/hyprpolkitagent.service").is_file(), "Falta hyprpolkitagent.")
        require(
            Path("/etc/pam.d/hyprlock").exists() or Path("/usr/lib/pam.d/hyprlock").exists(),
            "Falta la configuración PAM de hyprlock.",
        )
    missing = [cmd for cmd in deps if not shutil.which(cmd)]
    require(not missing, "Faltan componentes " + ", ".join(missing))
    verify(SRC / "hypr", SRC / "hyprland.lua")
    for f in [
        *(SRC / "hypr").glob("*.lua"),
        *(SRC / "shell").glob("*.qml"),
        SRC / "bin/xiuhcoatl",
        *(SRC / "bin/xiuh").glob("*.py"),
        *(SRC.glob("*.cpp")),
        SRC / "hyprland.lua",
    ]:
        require(migracion.OLD not in f.read_text().lower(), "Dependencia inesperada en " + f.name)
    print("Lua validado y entorno disponible. No hay llamadas al escritorio anterior en la sesión nueva.")


def ensure_unlocked():
    require(not errors(), "Hay errores de Hyprland previos al cambio.")
    if not LAB:
        session = os.getenv("XDG_SESSION_ID") or "self"
        for key, value in [("LockedHint", "no"), ("Active", "yes")]:
            output = read(["loginctl", "show-session", session, "-p", key, "--value"])
            require(output == value, "La sesión cambió, está bloqueada o no está activa.")
        require(not any(name == "hyprlock" for *_, name in migracion.processes()), "Hay un bloqueo en curso.")


def keyboard_layout():
    return json.loads(read(["hyprctl", "getoption", "input:kb_layout", "-j"]))["str"]


def reload(previous=None, layout=None):
    run(["hyprctl", "reload"])
    time.sleep(0.5)
    require(not errors(), "Hyprland rechazó la recarga. " + str(errors())[:360])
    if previous is not None:
        require(not (previous - bindings()), "La recarga perdió una combinación de teclas.")
        if layout:
            require(keyboard_layout() == layout, "Cambió la distribución de teclado de la sesión.")


def files(binary):
    entries = {ORBIT: binary, CTL: SRC / "bin/xiuhcoatl"}
    for item in (SRC / "bin/xiuh").glob("*.py"):
        entries[MODULES / item.name] = item
    for item in (SRC / "hypr").glob("*.lua"):
        entries[HYPR / "xiuhcoatl" / item.name] = item
    for item in (SRC / "shell").rglob("*"):
        if item.is_file() and item.suffix in (".qml", ".png", ".svg"):
            entries[CONF / item.relative_to(SRC)] = item
    for name in ["Mark.qml", "Caption.qml", "Glyph.qml"]:
        entries[CONF / "shell" / name] = SRC / "qml" / name
    entries[CONF / "shell/dvg_orbitron.ttf"] = SRC / "assets/dvg_orbitron.ttf"
    entries[CONF / "shell/dvg_orb_1_0.png"] = SRC / "assets/orbita/dvg_orb_1_0.png"
    for name in ("hypridle.conf", "hyprlock.conf"):
        entries[CONF / name] = SRC / name
    entries[ROOT] = SRC / "hyprland.lua"
    return entries


def build(temp, path):
    if path:
        exe = path.resolve()
    else:
        sp.run(
            [CMAKE, "-S", SRC, "-B", temp, "-G", "Ninja", "-DCMAKE_BUILD_TYPE=Release", "-DDVG_TESTS=ON"],
            check=True,
        )
        sp.run([CMAKE, "--build", temp, "-j", "3"], check=True)
        sp.run(["ctest", "--test-dir", temp, "--output-on-failure"], check=True)
        exe = Path(temp) / "dvg-orbita"
    require(
        exe.is_file() and os.access(exe, os.X_OK) and exe.read_bytes()[:4] == b"\x7fELF",
        "El ejecutable del cajón no es válido.",
    )
    require("not found" not in read(["ldd", exe]), "Faltan bibliotecas del cajón.")
    return exe


def backup(paths):
    folder = STATE / ("respaldo-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    folder.mkdir(parents=True, mode=0o700)
    index = {}
    for f in paths:
        key = relative(f)
        safe_path(key)
        require(not f.exists() or f.is_file(), "Destino inesperado " + key)
        index[key] = fingerprint(f)
        if f.exists():
            dest = folder / key
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(f, dest)
    write_json(folder / "archivos.json", index)
    return folder


def snapshot(folder):
    require(
        folder.parent.resolve() == STATE.resolve() and folder.name.startswith("respaldo-"),
        "Respaldo fuera del directorio de estado.",
    )
    data = json.loads((folder / "archivos.json").read_text())
    for key, sha in data.items():
        safe_path(key)
        if sha is not None:
            require(fingerprint(folder / key) == sha, "El respaldo difiere de su huella en " + key)
    return data


def restore(folder):
    data = snapshot(folder)
    # Originals first, then the Lua root, then remove only the files we added.
    for key, sha in sorted(data.items(), key=lambda kv: (kv[1] is None, kv[0] == relative(ROOT))):
        path = safe_path(key)
        if sha:
            original = folder / key
            write(path, original.read_bytes(), stat.S_IMODE(original.stat().st_mode))
        elif path.exists():
            path.unlink()
    for path in (CONF / "shell/dock", CONF / "shell", CONF, MODULES, HYPR / "xiuhcoatl"):
        with contextlib.suppress(OSError):
            path.rmdir()


def stop_new():
    if CTL.is_file():
        run([CTL, "stop"], check=False)
        if ORBIT.is_file():
            run([ORBIT, "--close"], check=False)
        for _ in range(35):
            if not any(k.startswith("xiuhcoatl-") or k == "dvg-inicio" for k in layer_set()):
                break
            time.sleep(0.13)


def start_new():
    dispatch('"$HOME/.local/bin/xiuhcoatl" start')


def verify_new(remote):
    until = time.monotonic() + 17
    status = "Arrancando"
    while time.monotonic() < until:
        layers = layer_set()
        if {"xiuhcoatl-barra", "xiuhcoatl-fondo", "dvg-inicio"}.issubset(layers):
            status = read([CTL, "estado"], check=False, timeout=5)
            idle = LAB or any(
                name == "hypridle" and str(CONF / "hypridle.conf") in migracion.args(pid)
                for pid, _, _, name in migracion.processes()
            )
            if (
                "panel listo" in status
                and any(s in status for s in ("Inicio visible", "Inicio cubierto"))
                and notification_owner() in layers["xiuhcoatl-barra"]
                and idle
                and (LAB or active(POLKIT))
            ):
                require(not errors(), "Aparecieron errores de configuración.")
                require(
                    not remote or active("tanatl-escritorio.service"),
                    "Se perdió el servicio de escritorio remoto.",
                )
                require(not migracion.daemon(), "El escritorio anterior sigue activo.")
                print(status)
                print("Inicio, barra, fondo y notificaciones comprobados.")
                return
        time.sleep(0.25)
    raise RuntimeError("No se confirmó la interfaz completa. " + status[:130])


def start_previous(meta):
    if meta.get("old_shell"):
        if active(POLKIT) and not meta.get("polkit"):
            run(["systemctl", "--user", "stop", POLKIT], check=False)
        if migracion.daemon() is None:
            dispatch(migracion.DAEMON + " start")
    if meta.get("old_home") and ORBIT.is_file():
        dispatch('"$HOME/.local/bin/dvg-orbita" --inicio')


def current():
    return json.loads(STATUS.read_text()) if STATUS.exists() else None


def check_managed(old):
    bad = []
    for key, sha in old["files"].items():
        if fingerprint(safe_path(key)) != sha:
            bad.append(key)
    require(not bad, "Se conservaron cambios locales. Revisa antes de reemplazar " + ", ".join(bad))


def auth_enabled(profile):
    owned = [relative(path) in profile["files"] for path in AUTH_FILES]
    require(all(owned) or not any(owned), "Inventario de autenticación incompleto.")
    return all(owned)


def check_auth_idle():
    require(
        not any(w.get("class") == "hyprpolkitagent" for w in hypr("clients"))
        and (LAB or not any(name.startswith("polkit-agent-he") for *_, name in migracion.processes())),
        "Hay una autorización en curso. Termínala antes de cambiar el tema.",
    )


def clean_auth_dirs():
    for path in [*(p.parent for p in AUTH_FILES), AUTH]:
        with contextlib.suppress(OSError):
            path.rmdir()


def reload_agent(running):
    if LAB:
        return
    run(["systemctl", "--user", "daemon-reload"], timeout=20)
    if running:
        check_auth_idle()
        run(["systemctl", "--user", "restart", POLKIT], timeout=12)
        time.sleep(0.5)
        require(active(POLKIT), "El agente de Polkit no se inició.")


def authentication(old, enable):
    """Aplica solo la apariencia de Polkit, sin detener la barra ni el escritorio."""
    require(old is not None, "Activa primero el perfil de Xiuhcóatl.")
    check_managed(old)
    enabled = auth_enabled(old)
    if enabled == enable:
        print("El tema de autenticación ya está seleccionado.")
        return
    ensure_unlocked()
    check_auth_idle()
    if enable:
        rules = HYPR / "xiuhcoatl/rules.lua"
        require('name = "autenticacion-dvg"' in rules.read_text(), "Actualiza antes el perfil de Xiuhcóatl.")
        for path in AUTH_FILES:
            require(not os.path.lexists(path), "Se conservó el archivo sin inventario " + relative(path))
        for path in (HYPR / "hyprtoolkit.conf", HOME / ".config/hyprpolkitagent/hyprpolkitagent.conf"):
            require(not os.path.lexists(path), "Ya tienes un tema personal en " + str(path))
    updated = {**old, "files": old["files"].copy()}
    sources = {p: (SRC / "autenticacion" / p.name).read_bytes() for p in AUTH_FILES} if enable else {}
    previous, layout = bindings(), keyboard_layout()
    running = active(POLKIT)
    folder = backup([*AUTH_FILES, STATUS])
    snapshot(folder)
    print("Respaldo verificado en", folder, flush=True)
    service_changed = False
    try:
        for path in AUTH_FILES:
            key = relative(path)
            if enable:
                write(path, sources[path])
                updated["files"][key] = hashlib.sha256(sources[path]).hexdigest()
            else:
                path.unlink()
                del updated["files"][key]
        check_managed(updated)
        reload(previous, layout)
        ensure_unlocked()
        check_auth_idle()
        service_changed = True
        reload_agent(running)
        write_json(STATUS, updated)
    except BaseException:
        restore(folder)
        if enable:
            clean_auth_dirs()
        reload()
        if service_changed:
            reload_agent(running)
        raise
    if not enable:
        clean_auth_dirs()
    print("Autenticación DVG activa." if enable else "Aspecto original de autenticación restaurado.")


def install(binary, old, engine=None):
    entries = files(binary)
    # Do not take ownership of an existing wallpaper or its symlink. On new
    # installations, track only the two files actually added to this account.
    for dest, source in WALLS.items():
        if (not old and not os.path.lexists(dest)) or (old and relative(dest) in old["files"]):
            entries[dest] = source
    stock = not old and migracion.stock_profile(ROOT)
    # Only explicit, user-built engines may be added. Versioned by Qt patch.
    if old:
        for key in old["files"]:
            dest = safe_path(key)
            if dest.parent == ENGINES or dest in AUTH_FILES:
                entries[dest] = dest
    if engine:
        require(engine.is_file() and os.access(engine, os.X_OK), "Motor local no ejecutable.")
        require(ENGINE in entries or not ENGINE.exists(), "Ya existe otro motor sin inventario.")
        version = read([engine, "--version", "--verbose"])
        require(
            "Quickshell: 0.3.2" in version
            and f"Qt: {QT}" in version
            and ("built against" not in version or f"built against {QT})" in version),
            "El motor no es Quickshell 0.3.2 para la versión de Qt instalada.",
        )
        entries[ENGINE] = engine
    if old:
        check_managed(old)
        prior_keys = set(old["files"])
        next_keys = {relative(f) for f in entries}
        require(prior_keys <= next_keys, "Se retiraron archivos de la versión instalada.")
        # New components never replace unmanaged files. Preserve the initial
        # recovery snapshot, even after multiple feature upgrades.
        for key in next_keys - prior_keys:
            path = safe_path(key)
            require(path.parent in (MODULES, CONF / "shell", ENGINES)
                    and not os.path.lexists(path), "Se conservó el archivo sin inventario " + key)
        if read([CTL, "recording"]) == "true":
            raise RuntimeError("Termina la grabación antes de actualizar el escritorio.")
    else:
        allowed = {ROOT}
        if OLDSTATE.exists() and ORBIT.is_file():
            if json.loads(OLDSTATE.read_text()).get("binario") == fingerprint(ORBIT):
                allowed.add(ORBIT)
        if not LAB:
            require(
                not ROOT.exists() or fingerprint(ROOT) == OLD_ROOT or stock,
                "Perfil personalizado detectado. Se conservó sin cambios. Usa --exportar para integrar tus ajustes.",
            )
        for path in entries:
            require(
                path in allowed or not path.exists(), "Ya existe un archivo sin inventario en " + str(path)
            )
    ensure_unlocked()
    remote = active("tanatl-escritorio.service")
    previous = bindings()
    layout = keyboard_layout() if ROOT.exists() and not LAB else None
    if stock:
        # These four commands exist only in 1.1.2. All other shortcuts must
        # survive activation. The full 1.x set returns with --quitar.
        obsolete = {("TAB", 64), ("E", 65), ("P", 65), ("S", 65)}
        for binding in list(previous):
            key, mask, code, release = binding
            if not release and not code and (key.upper(), mask) in obsolete:
                del previous[binding]
        print("Los cuatro atajos de los paneles exclusivos de 1.1.2 vuelven con --quitar.")
    pid = migracion.daemon() if not old else None
    if pid:
        migracion.check_groups(pid)
    if not LAB and not old and ROOT.exists():
        require(bool(pid), "No se identificó el panel previo de la sesión.")
    meta = old or {"old_shell": bool(pid), "old_home": ORBIT.is_file(), "polkit": active(POLKIT)}
    assets = [CONF / "preferencias.json", CONF / "zona.json"]
    folder = backup([*entries, *assets, STATUS])
    snapshot(folder)
    print("Respaldo verificado en", folder, flush=True)
    if not old:
        meta["original"] = folder.name
    stopped = False
    replaced = False
    try:
        if old:
            stop_new()
            stopped = True
        if not old and ORBIT.exists():
            run([ORBIT, "--close"], check=False)
            run([ORBIT, "--detener-inicio"], check=False)
            time.sleep(0.22)
        if not old:
            style, zone = migracion.preferences()
            if not assets[0].exists():
                write_json(assets[0], style)
            if zone and not assets[1].exists():
                write_json(assets[1], zone)
        for dest, source in entries.items():
            if dest != ROOT and fingerprint(dest) != fingerprint(source):
                write(
                    dest,
                    source.read_bytes(),
                    0o755 if dest in (CTL, ORBIT) or dest.parent == ENGINES else 0o600,
                )
        require(
            fingerprint(ROOT) == snapshot(folder)[relative(ROOT)],
            "La configuración fue editada durante el cambio.",
        )
        write(ROOT, entries[ROOT].read_bytes(), 0o600)
        reload(previous, layout)
        ensure_unlocked()
        if pid:
            migracion.stop(pid)
            stopped = True
        if not old:
            queue_welcome(STATE)
        start_new()
        replaced = True
        verify_new(remote)
        if not old:
            meta["archived"] = migracion.archive(folder)
        meta.update({"version": "2.1.0", "files": {relative(p): fingerprint(p) for p in entries}})
        write_json(STATUS, meta)
        check_managed(meta)
        print("Xiuhcóatl instalado. Atajos activos", sum(bindings().values()))
    except BaseException:
        print("Restaurando la configuración de entrada.", file=sys.stderr, flush=True)
        if replaced:
            stop_new()
        if not old:
            migracion.unarchive(folder)
        restore(folder)
        if ROOT.is_file():
            reload()
        if old and stopped:
            start_new()
        elif not old:
            start_previous(meta)
        raise


def remove(old):
    require(old is not None, "No hay una instalación registrada.")
    check_managed(old)
    ensure_unlocked()
    themed = auth_enabled(old)
    if themed:
        check_auth_idle()
    running = themed and active(POLKIT)
    folder = STATE / old["original"]
    index = snapshot(folder)
    if old.get("old_shell"):
        require(Path(migracion.DAEMON).exists(), "El escritorio original ya no está instalado.")
    if old.get("archived"):
        require(
            (folder / "modulos-anteriores").is_dir() and not migracion.PROFILE.exists(),
            "No se pueden restablecer los módulos anteriores de forma segura.",
        )
    additions = [safe_path(key) for key in old["files"] if key not in index]
    require(
        all(path.parent in (ENGINES, MODULES, CONF / "shell") or path in AUTH_FILES for path in additions),
        "El inventario no coincide con el respaldo."
    )
    safety = backup([safe_path(key) for key in index] + additions)
    print("Respaldo de los cambios y las preferencias en", safety, flush=True)
    stop_new()
    try:
        migracion.unarchive(folder)
        restore(folder)
        for path in additions:
            if fingerprint(path) == old["files"][relative(path)]:
                path.unlink()
        if themed:
            clean_auth_dirs()
        for path in (CONF / "shell", CONF, MODULES):
            with contextlib.suppress(OSError):
                path.rmdir()
        with contextlib.suppress(OSError):
            ENGINES.rmdir()
        if ROOT.exists():
            reload()
        if themed:
            reload_agent(running)
        start_previous(old)
        if old.get("old_shell"):
            for _ in range(80):
                if migracion.daemon() and "qs-dock" in layer_set():
                    break
                time.sleep(0.15)
            require(migracion.daemon() is not None, "No arrancó el panel anterior.")
        print("Se restauró el perfil previo.")
    except BaseException:
        print("Falló la restauración. Recuperando Xiuhcóatl.", file=sys.stderr)
        pid = migracion.daemon()
        if pid:
            migracion.stop(pid)
        if ORBIT.exists():
            run([ORBIT, "--detener-inicio"], check=False)
        if old.get("archived") and migracion.can_archive():
            migracion.archive(safety)
        restore(safety)
        reload()
        if themed:
            reload_agent(running)
        start_new()
        verify_new(False)
        raise


def export_profile(destination, binary):
    """Write to a new directory only. No user settings, services or live session."""
    destination = destination.expanduser().absolute()
    require(not destination.exists(), "Elige una carpeta nueva. El destino ya existe.")
    verify(SRC / "hypr", SRC / "hyprland.lua")
    destination.mkdir(mode=0o700, parents=True)
    for path, source in files(binary).items():
        write(destination / relative(path), source.read_bytes(), 0o755 if path in (CTL, ORBIT) else 0o600)
    for name in ("taberna", "castillo"):
        wall = SRC / "fondos" / (name + ".png")
        write(destination / ".local/share/dvg-os/fondos" / ("dvg-" + name + ".png"), wall.read_bytes())
    write_json(
        destination / relative(CONF) / "preferencias.json",
        {
            "awake": False,
            "dnd": False,
            "clockStyle": "heraldico",
            "seconds": True,
            "autohide": False,
            "dock": True,
            "workspaces": True,
            "wallpaper": "",
            "weather": False,
        },
    )
    queue_welcome(destination / relative(STATE))
    print("Perfil autónomo generado en", destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_mutually_exclusive_group()
    commands.add_argument("--comprobar", action="store_true", help="validar sin instalar")
    commands.add_argument("--estado", action="store_true", help="comprobar la instalación activa")
    commands.add_argument("--autenticacion", choices=("dvg", "original"), help="cambiar el tema de Polkit")
    commands.add_argument("--quitar", action="store_true", help="restablecer el perfil original")
    parser.add_argument("--binario", type=Path, help="ejecutable dvg-orbita compilado localmente")
    parser.add_argument("--motor", type=Path, help="Quickshell 0.3.2 compilado para el Qt de esta laptop")
    commands.add_argument(
        "--exportar", type=Path, metavar="DESTINO", help="generar un perfil limpio sin tocar la sesión"
    )
    options = parser.parse_args()
    if options.exportar:
        require(not options.motor, "El perfil exportado usa el Quickshell de la distribución.")
        with tempfile.TemporaryDirectory(prefix="xiuh-build-") as temp:
            export_profile(options.exportar, build(temp, options.binario))
        return
    if options.comprobar:
        preflight()
        return
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (STATE / ".cambio").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        old = current()
        if options.quitar:
            remove(old)
        elif options.autenticacion:
            authentication(old, options.autenticacion == "dvg")
        elif options.estado:
            require(old is not None, "Sin instalación registrada.")
            check_managed(old)
            snapshot(STATE / old["original"])
            verify(HYPR / "xiuhcoatl", ROOT)
            verify_new(False)
            print("Tema de autenticación", "DVG" if auth_enabled(old) else "original")
            print("Huellas, configuración y copia original correctas.")
        else:
            preflight()
            with tempfile.TemporaryDirectory(prefix="xiuh-build-") as temp:
                install(build(temp, options.binario), old, options.motor)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError, sp.SubprocessError) as error:
        print("Xiuhcóatl ·", error, file=sys.stderr)
        sys.exit(1)
