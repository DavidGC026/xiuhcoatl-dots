#!/usr/bin/env python3
"""Teléfonos de Mis equipos: pantalla con scrcpy, archivos y avisos con adb y KDE Connect.

Solo actúa sobre teléfonos que adb o KDE Connect ya reconocen; nunca prueba direcciones.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time

KDE = "org.kde.kdeconnect"
KDE_ROOT = "/modules/kdeconnect"
DOWNLOADS = "/sdcard/Download"
LARGE = 20_000_000  # Desde este tamaño también se avisa al empezar.
PAIRING = "_adb-tls-pairing._tcp"
CONNECT = "_adb-tls-connect._tcp"
STATES = "device|unauthorized|offline|authorizing|connecting|recovery|sideload|bootloader|no permissions"
# Una sola consulta por teléfono. Es texto fijo: no se le agregan datos externos.
PROBE = "; echo @@; ".join((
    "getprop ro.serialno", "getprop ro.product.marketname", "getprop ro.product.model",
    "getprop ro.build.version.release", "settings get global device_name",
    "ip -4 -o addr show up", "dumpsys battery"))


def run(args, timeout=6, text=None):
    """Ejecuta sin shell. Devuelve (código, salida); nunca lanza por fallos del programa."""
    try:
        p = subprocess.run(args, input=text, stdin=subprocess.DEVNULL if text is None else None, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=timeout)
        return p.returncode, p.stdout
    except (OSError, subprocess.SubprocessError):
        return 124, ""


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()[:24]


# --- adb -------------------------------------------------------------------

def adb_running():
    """Consulta el puerto local: `adb devices` encendería el servicio sin que nadie lo pida."""
    try:
        with socket.create_connection(("127.0.0.1", 5037), timeout=0.5):
            return True
    except OSError:
        return False


def parse_devices(output):
    rows = []
    for line in output.splitlines():
        match = re.match(rf"^(\S.*?)\s+({STATES})\b(.*)$", line)
        if not match or line.startswith(("*", "List of")):
            continue
        serial, state, rest = match.groups()
        model = re.search(r"\bmodel:(\S+)", rest)
        via = "USB" if " usb:" in rest else "Emulador" if serial.startswith("emulator-") else "Wi-Fi" if ":" in serial or CONNECT in serial else "USB"
        rows.append({"serial": serial, "state": state, "via": via, "model": model.group(1).replace("_", " ") if model else ""})
    return rows


def parse_battery(text):
    values = dict(re.findall(r"^\s*([A-Za-z ]+): (\S+)\s*$", text, re.M))
    try:
        level = round(100 * int(values["level"]) / int(values.get("scale", 100)))
    except (KeyError, ValueError, ZeroDivisionError):
        return None
    return {"level": level, "charging": values.get("status") in {"2", "5"}}


def probe(row):
    """Completa los datos de un teléfono autorizado."""
    row = dict(row, key=row["serial"], names=[row["model"]], ips=[], android="", battery=None)
    if row["state"] != "device":
        return row
    code, out = run(["adb", "-s", row["serial"], "shell", PROBE])
    parts = [p.strip() for p in out.split("@@")]
    if code or len(parts) != 7:
        return row
    serialno, market, model, android, name, addresses, battery = parts
    row["key"] = serialno or row["serial"]
    row["names"] = [n for n in (name if name != "null" else "", market, model) if n] or row["names"]
    row["ips"] = [ip for ip in re.findall(r"\binet (\d+(?:\.\d+){3})", addresses) if not ip.startswith("127.")]
    row["android"] = android
    row["battery"] = parse_battery(battery)
    return row


def adb_phones():
    if not shutil.which("adb"):
        return {"available": False, "message": "Falta adb. Instala android-tools para ver la pantalla del teléfono."}, []
    if not adb_running():
        return {"available": False, "message": "adb está apagado. Pulsa «Buscar teléfonos» para encenderlo."}, []
    rows = parse_devices(run(["adb", "devices", "-l"])[1])
    if not rows:
        return {"available": True, "message": ""}, []
    with ThreadPoolExecutor(max_workers=4) as pool:
        found = list(pool.map(probe, rows))
    # El mismo teléfono puede estar por cable y por Wi-Fi: se queda la mejor conexión.
    found.sort(key=lambda r: (r["state"] != "device", r["via"] != "USB"))
    unique = {}
    for row in found:
        unique.setdefault(row["key"], row)
    return {"available": True, "message": ""}, list(unique.values())


# --- KDE Connect -----------------------------------------------------------

def bus(*args, timeout=6):
    """Llama al bus de sesión sin arrancar servicios. Devuelve los datos o None."""
    code, out = run(["busctl", "--user", "--json=short", "--auto-start=no", f"--timeout={timeout}", "call", *args], timeout + 2)
    if code:
        return None
    try:
        return json.loads(out)["data"] if out.strip() else []
    except (ValueError, KeyError, TypeError):
        return None


def kde_call(device, plugin, method, *args, timeout=6):
    path = f"{KDE_ROOT}/devices/{device}" + (f"/{plugin}" if plugin else "")
    return bus(KDE, path, f"{KDE}.device" + (f".{plugin}" if plugin else ""), method, *args, timeout=timeout)


def kde_props(device, plugin=""):
    path = f"{KDE_ROOT}/devices/{device}" + (f"/{plugin}" if plugin else "")
    data = bus(KDE, path, "org.freedesktop.DBus.Properties", "GetAll", "s", f"{KDE}.device" + (f".{plugin}" if plugin else ""))
    return {k: v.get("data") for k, v in data[0].items()} if data else {}


def kde_device(identifier):
    props = kde_props(identifier)
    if not props or props.get("type") not in {None, "phone", "smartphone", "tablet", "tv"}:
        return None
    paired, reachable = bool(props.get("isPaired")), bool(props.get("isReachable"))
    row = {"id": identifier, "name": str(props.get("name") or "Teléfono")[:160], "paired": paired, "reachable": reachable, "requested": bool(props.get("isPairRequested")), "key": str(props.get("verificationKey") or ""), "ips": [str(ip) for ip in props.get("reachableAddresses") or []], "plugins": [], "battery": None}
    if paired and reachable:
        row["plugins"] = [p.removeprefix("kdeconnect_") for p in (kde_call(identifier, "", "loadedPlugins") or [[]])[0]]
        if "battery" in row["plugins"]:
            battery = kde_props(identifier, "battery")
            if isinstance(battery.get("charge"), int) and battery["charge"] >= 0:
                row["battery"] = {"level": battery["charge"], "charging": bool(battery.get("isCharging"))}
    return row


def kde_phones():
    if not shutil.which("busctl") or not shutil.which("kdeconnect-cli"):
        return {"available": False, "message": "KDE Connect no está instalado. Sin él no se puede hacer sonar el teléfono ni ver sus archivos."}, []
    data = bus(KDE, KDE_ROOT, f"{KDE}.daemon", "devices", "bb", "false", "false")
    if data is None:
        return {"available": False, "message": "KDE Connect está apagado. Pulsa «Buscar teléfonos» para encenderlo."}, []
    ids = [i for i in data[0] if re.fullmatch(r"[0-9A-Za-z_]+", i)][:16] if data else []
    if not ids:
        return {"available": True, "message": "KDE Connect no ve ningún teléfono. Abre su app en el teléfono, en la misma red."}, []
    with ThreadPoolExecutor(max_workers=4) as pool:
        rows = [r for r in pool.map(kde_device, ids) if r and (r["paired"] or r["reachable"])]
    return {"available": True, "message": ""}, rows


# --- Lista única -----------------------------------------------------------

def merge(adb, kde):
    """Une ambas listas por IP o por un nombre que no se repita; ante la duda, quedan aparte."""
    phones, free = [], list(kde)
    for a in adb:
        names = {n.casefold() for n in a["names"]}
        host = a["serial"].rpartition(":")[0]
        same = [k for k in free if set(k["ips"]) & {*a["ips"], host}]
        if not same:
            same = [k for k in free if k["name"].casefold() in names]
            if sum(bool(names & {n.casefold() for n in other["names"]}) for other in adb) > 1:
                same = []
        k = same[0] if len(same) == 1 else None
        if k:
            free.remove(k)
        phones.append(phone(a, k))
    return phones + [phone(None, k) for k in free]


def phone(a, k):
    ready = bool(a and a["state"] == "device")
    linked = bool(k and k["paired"] and k["reachable"])
    plugins = k["plugins"] if linked else []
    if ready:
        detail = "Pantalla lista por " + a["via"]
    elif a:
        detail = "Acepta la conexión en la pantalla del equipo" if a["state"] in {"unauthorized", "authorizing"} else "No responde por adb"
    else:
        detail = "Sin acceso a la pantalla"
    if linked:
        detail += " · KDE Connect vinculado"
    elif k and k["requested"]:
        detail += " · Acepta la vinculación en el teléfono" + (f" (clave {k['key']})" if k["key"] else "")
    elif k:
        detail += " · KDE Connect " + ("sin conexión: abre su app en el teléfono" if k["paired"] else "sin vincular")
    return {
        "id": digest("adb:" + a["key"] if a else "kde:" + k["id"]),
        "name": (k["name"] if k else a["names"][0] if a["names"] and a["names"][0] else "Equipo Android")[:160],
        "android": a["android"] if a else "", "online": ready or linked, "detail": detail,
        "battery": (k and k["battery"]) or (a and a["battery"]) or None,
        "can": {"screen": ready and bool(shutil.which("scrcpy")), "send": ready or "share" in plugins, "browse": "sftp" in plugins, "ring": "findmyphone" in plugins, "link": bool(k and k["reachable"] and not k["paired"] and not k["requested"])},
        "_adb": a["serial"] if ready else "", "_kde": k["id"] if k else "",
    }


def discover():
    with ThreadPoolExecutor(max_workers=2) as pool:
        adb, kde = pool.submit(adb_phones), pool.submit(kde_phones)
        (adb_state, adb_rows), (kde_state, kde_rows) = adb.result(), kde.result()
    warnings = [s["message"] for s in (adb_state, kde_state) if s["message"]]
    if not shutil.which("scrcpy"):
        warnings.append("Falta scrcpy. Instálalo para ver y controlar la pantalla.")
    return merge(adb_rows, kde_rows), warnings


def status():
    phones, warnings = discover()
    # Los seriales y los identificadores de KDE Connect no salen del script.
    return {"ok": True, "phones": [{k: v for k, v in p.items() if not k.startswith("_")} for p in phones], "warnings": warnings, "qr": bool(shutil.which("qrencode") and shutil.which("adb"))}


def search():
    """Acción explícita: aquí sí se encienden adb y KDE Connect."""
    if shutil.which("adb"):
        run(["adb", "start-server"], 10)
    if shutil.which("kdeconnect-cli"):
        run(["kdeconnect-cli", "--refresh"], 8)
    time.sleep(2)
    return status()


def find(identifier, need):
    row = next((p for p in discover()[0] if p["id"] == identifier), None)
    if not row:
        raise ValueError("El teléfono ya no está conectado. Actualiza la lista.")
    if not row["can"][need]:
        raise ValueError("Esa acción ya no está disponible en el teléfono. Actualiza la lista.")
    return row


# --- Emparejar -------------------------------------------------------------

def services(kind):
    rows = []
    for line in run(["adb", "mdns", "services"])[1].splitlines():
        parts = [p.strip() for p in line.split("\t")]
        if len(parts) == 3 and parts[1].rstrip(".") == kind:
            rows.append((parts[0], parts[2]))
    return rows


def endpoint(value):
    host, _, port = value.strip().rpartition(":")
    try:
        ip = ipaddress.ip_address(host.strip("[]"))
        if not 0 < int(port) < 65536 or ip.is_multicast or ip.is_unspecified:
            raise ValueError
    except ValueError:
        raise ValueError("Escribe la dirección como aparece en el teléfono, por ejemplo 192.168.1.20:37000.") from None
    return f"[{ip}]:{int(port)}" if ip.version == 6 else f"{ip}:{int(port)}"


def pair(address, code):
    # El código va por la entrada estándar: en los argumentos lo vería cualquier usuario.
    _, out = run(["adb", "pair", address], 20, code + "\n")
    if "Successfully paired" not in out:
        raise ValueError("El teléfono rechazó el código. Genera otro en Depuración inalámbrica e inténtalo de nuevo.")
    host = address.rpartition(":")[0]
    for _ in range(8):
        for _, target in services(CONNECT):
            if target.rpartition(":")[0] == host:
                # adb suele conectarse solo; repetir la conexión no tiene efecto.
                if "connected to" in run(["adb", "connect", target], 8)[1]:
                    return {"ok": True, "message": "Teléfono emparejado y conectado."}
        time.sleep(1)
    return {"ok": True, "message": "Teléfono emparejado. Si no aparece, apaga y enciende la Depuración inalámbrica."}


def need_adb():
    if not shutil.which("adb"):
        raise ValueError("Falta adb. Instala android-tools.")
    run(["adb", "start-server"], 10)


def pair_code(code, address=""):
    code = re.sub(r"\s", "", code)
    if not re.fullmatch(r"\d{6}", code):
        raise ValueError("El código de vinculación tiene seis números.")
    if address.strip():
        address = endpoint(address)
        need_adb()
        return pair(address, code)
    need_adb()
    found = []
    for _ in range(5):
        found = services(PAIRING)
        if found:
            break
        time.sleep(1)
    if len(found) != 1:
        raise ValueError("Hay varios teléfonos esperando. Escribe también la dirección que muestra el tuyo." if found else "No se encontró el teléfono. Deja abierta la ventana del código o escribe también su dirección.")
    return pair(endpoint(found[0][1]), code)


def pair_qr(emit, wait=120):
    """Muestra un QR de un solo uso y espera a que el teléfono lo lea."""
    if not shutil.which("qrencode"):
        raise ValueError("Falta qrencode. Usa el código de seis números.")
    need_adb()
    name, password = "xiuhcoatl-" + secrets.token_hex(4), secrets.token_hex(6)
    handle, path = tempfile.mkstemp(prefix="xiuhcoatl-qr-", suffix=".png", dir=os.environ.get("XDG_RUNTIME_DIR"))
    os.close(handle)
    try:
        if run(["qrencode", "-t", "PNG", "-s", "8", "-m", "3", "-o", path], 5, f"WIFI:T:ADB;S:{name};P:{password};;")[0]:
            raise ValueError("No se pudo crear el QR. Usa el código de seis números.")
        emit({"ok": True, "qr": path})
        limit = time.monotonic() + wait
        while time.monotonic() < limit:
            target = next((address for service, address in services(PAIRING) if service == name), None)
            if target:
                return pair(endpoint(target), password)
            time.sleep(1)
        raise ValueError("El QR venció sin que el teléfono lo leyera. Genera otro.")
    finally:
        Path(path).unlink(missing_ok=True)


def link(identifier, emit, wait=30):
    row = find(identifier, "link")
    if kde_call(row["_kde"], "", "requestPairing") is None:
        raise ValueError("KDE Connect no pudo pedir la vinculación.")
    time.sleep(1)
    key = kde_props(row["_kde"]).get("verificationKey")
    emit({"ok": True, "message": f"Acepta la vinculación en {row['name']}" + (f" si muestra la clave {key}." if key else ".")})
    limit = time.monotonic() + wait
    while time.monotonic() < limit:
        if kde_props(row["_kde"]).get("isPaired"):
            return {"ok": True, "message": f"{row['name']} vinculado con KDE Connect."}
        time.sleep(1)
    raise ValueError("Nadie aceptó la vinculación en el teléfono. Inténtalo de nuevo.")


# --- Acciones --------------------------------------------------------------

def input_blocked(serial):
    """Xiaomi impide simular toques por adb salvo con un ajuste extra. La tecla 0 no hace nada."""
    return "INJECT_EVENTS" in run(["adb", "-s", serial, "shell", "input keyevent 0"], 8)[1]


def screen(identifier):
    row = find(identifier, "screen")
    # Alternativa: scrcpy se presenta como un teclado y un ratón físicos, que no requieren ese permiso.
    blocked = input_blocked(row["_adb"])
    control = ["--keyboard=uhid", "--mouse=uhid"] if blocked else []
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "serpantinum"
    state.mkdir(parents=True, exist_ok=True)
    log = state / "scrcpy.log"
    with open(log, "w") as out:
        p = subprocess.Popen(["scrcpy", "--serial=" + row["_adb"], "--window-title=" + row["name"], *control], stdin=subprocess.DEVNULL, stdout=out, stderr=out, start_new_session=True)
    try:
        code = p.wait(timeout=4)
    except subprocess.TimeoutExpired:
        if blocked:
            notify(f"Control de {row['name']}", "Haz clic en su pantalla para usar tu ratón y teclado. Alt izquierdo los suelta.")
        return {"ok": True, "message": f"Pantalla de {row['name']} abierta."}
    if code:
        errors = [line.partition("ERROR: ")[2] for line in log.read_text(errors="replace").splitlines() if "ERROR: " in line]
        raise ValueError("scrcpy no pudo abrir la pantalla" + (": " + errors[0][:200] if errors else ".") + f"\nDetalles en {log}")
    return {"ok": True, "message": "La pantalla se cerró."}


def free_name(name, taken):
    """Nunca reemplaza un archivo del teléfono. Su almacenamiento no distingue mayúsculas."""
    stem, suffix = os.path.splitext(name)
    candidate, number = name, 1
    while candidate.casefold() in taken:
        candidate, number = f"{stem} ({number}){suffix}", number + 1
    taken.add(candidate.casefold())
    return candidate


def push(serial, files):
    code, out = run(["adb", "-s", serial, "shell", "ls -1a " + DOWNLOADS], 10)
    if code:
        return [f.name for f in files]
    taken, failed = {line.strip().casefold() for line in out.splitlines()}, []
    for f in files:
        target = f"{DOWNLOADS}/{free_name(f.name, taken)}"
        if run(["adb", "-s", serial, "push", str(f), target], 3600)[0]:
            failed.append(f.name)
            # El destino no existía antes de este envío: solo se borra la copia incompleta.
            run(["adb", "-s", serial, "shell", "rm -f " + shlex.quote(target)])
    return failed


def checked(paths):
    files = [Path(p) for p in paths]
    if not files or any(not f.is_absolute() or not f.is_file() for f in files):
        raise ValueError("Elige archivos que existan en este equipo; las carpetas no se pueden enviar.")
    return files


def send(identifier, paths):
    # Aparte del panel: cerrarlo o reiniciar el shell no corta un envío largo.
    # Por eso el resultado, bueno o malo, siempre llega como aviso.
    subprocess.Popen([sys.executable, os.path.abspath(__file__), "send-worker", identifier, *paths], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return {"ok": True, "message": "Enviando. Un aviso dirá cómo terminó."}


def plural(count):
    return "1 archivo" if count == 1 else f"{count} archivos"


def notify(title, body, urgent=False):
    if shutil.which("serpantinum-core"):
        run(["serpantinum-core", "notify", *(["--urgency", "critical"] if urgent else []), "--app", "Mis equipos", "--", title, body])


def send_worker(identifier, paths):
    try:
        files = checked(paths)
        row = find(identifier, "send")
        if row["_adb"]:
            # adb confirma cada archivo; KDE Connect solo acepta el pedido y no informa si falla.
            if sum(f.stat().st_size for f in files) > LARGE:
                notify(f"Enviando a {row['name']}", plural(len(files)))
            failed = push(row["_adb"], files)
            if failed:
                notify("No se enviaron todos los archivos", ", ".join(failed)[:300], True)
            else:
                notify(f"Enviado a {row['name']}", f"{plural(len(files))} en Descargas")
        elif kde_call(row["_kde"], "share", "shareUrls", "as", str(len(files)), *(f.as_uri() for f in files)) is None:
            raise ValueError("KDE Connect no aceptó el envío.")
        else:
            notify(f"Envío pedido a {row['name']}", "KDE Connect mostrará el avance en el teléfono.")
    except ValueError as error:
        notify("No se pudieron enviar los archivos", str(error), True)
    return {"ok": True}


def shared_folder(device, wait=6):
    """KDE Connect responde que ya montó antes de que la carpeta exista: hay que esperarla."""
    limit = time.monotonic() + wait
    while True:
        listed = (kde_call(device, "sftp", "getDirectories") or [{}])[0]
        folder = next(iter(listed), None) or (kde_call(device, "sftp", "mountPoint") or [""])[0]
        if folder and os.path.isdir(folder):
            return folder
        if time.monotonic() >= limit:
            raise ValueError("El teléfono se conectó, pero no compartió ninguna carpeta.")
        time.sleep(0.2)


def browse(identifier):
    row = find(identifier, "browse")
    mounted = kde_call(row["_kde"], "sftp", "mountAndWait", timeout=25)
    if not mounted or not mounted[0]:
        detail = (kde_call(row["_kde"], "sftp", "getMountError") or [""])[0]
        raise ValueError("No se pudieron abrir los archivos. Revisa en el teléfono el permiso de archivos de KDE Connect." + (f"\n{str(detail)[:200]}" if detail else ""))
    folder = shared_folder(row["_kde"])
    subprocess.Popen(["xdg-open", folder], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return {"ok": True, "message": f"Archivos de {row['name']} abiertos."}


def ring(identifier):
    row = find(identifier, "ring")
    if kde_call(row["_kde"], "findmyphone", "ring") is None:
        raise ValueError("KDE Connect no pudo hacer sonar el teléfono.")
    return {"ok": True, "message": f"{row['name']} está sonando. Detenlo desde el teléfono."}


def emit(value):
    print(json.dumps(value, ensure_ascii=False), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    for name in ("status", "search", "pair-qr"):
        sub.add_parser(name)
    code = sub.add_parser("pair-code")
    code.add_argument("code")
    code.add_argument("--address", default="")
    for name in ("link", "screen", "browse", "ring", "send", "send-worker"):
        item = sub.add_parser(name)
        item.add_argument("id")
        if name.startswith("send"):
            item.add_argument("files", nargs="+")
    args = parser.parse_args()
    # Al cancelar desde el panel también se borra el QR temporal.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    simple = {"status": status, "search": search}
    by_id = {"screen": screen, "browse": browse, "ring": ring}
    try:
        if args.action in simple:
            emit(simple[args.action]())
        elif args.action in by_id:
            emit(by_id[args.action](args.id))
        elif args.action == "link":
            emit(link(args.id, emit))
        elif args.action == "pair-qr":
            emit(pair_qr(emit))
        elif args.action == "pair-code":
            emit(pair_code(args.code, args.address))
        else:
            emit((send if args.action == "send" else send_worker)(args.id, args.files))
    except Exception as error:
        emit({"ok": False, "message": str(error) if isinstance(error, ValueError) else "No se pudo completar la acción. Revisa la conexión con el teléfono."})
        sys.exit(1)


if __name__ == "__main__":
    main()
