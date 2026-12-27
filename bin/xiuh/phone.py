# SPDX-License-Identifier: GPL-3.0-or-later
"""KDE Connect actions for currently paired and reachable devices."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
import time
from urllib.parse import unquote, urlsplit

from . import history

ID = re.compile(r"[a-zA-Z0-9_][-a-zA-Z0-9_]{0,127}")
LAB = os.getenv("XIUH_LAB") == "1"


def _run(*argv, timeout=8):
    return sp.run(argv, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.DEVNULL, timeout=timeout,
                  env={**os.environ, "LC_ALL": "C.UTF-8"}, check=True).stdout.decode(errors="replace").strip()


def _available():
    if LAB or not shutil.which("kdeconnect-cli"):
        return []
    try:
        ids = _run("kdeconnect-cli", "--list-available", "--id-only").splitlines()
    except (OSError, sp.SubprocessError):
        raise ValueError("KDE Connect no responde. Abre la aplicación y vuelve a buscar.") from None
    return list(dict.fromkeys(key for key in ids if ID.fullmatch(key)))


def _name(key):
    try:
        result = _run("busctl", "--user", "--json=short", "get-property", "org.kde.kdeconnect",
                      "/modules/kdeconnect/devices/" + key, "org.kde.kdeconnect.device", "name", timeout=2)
        name = json.loads(result)["data"]
        if isinstance(name, str) and name.strip():
            return " ".join(name.split())[:70]
    except (OSError, sp.SubprocessError, ValueError, KeyError, TypeError):
        pass
    return "Dispositivo · " + key[-6:]


def _check(key):
    if LAB or not ID.fullmatch(key) or key not in _available():
        raise ValueError("El teléfono ya no está conectado. Vuelve a buscarlo.")


def _device(key, *action, timeout=14):
    _check(key)
    try:
        return _run("kdeconnect-cli", "--device", key, *action, timeout=timeout)
    except (OSError, sp.SubprocessError):
        raise ValueError("No se pudo completar. Revisa la conexión y los complementos del teléfono.") from None


def _from_clipboard():
    # Read only file references. Never pull arbitrary clipboard text or secrets
    # into an argument, a preview or the settings file.
    try:
        raw = _run("wl-paste", "--no-newline", "--type", "text/uri-list", timeout=3)
        urls = [url for url in raw.splitlines() if url and not url.startswith("#")]
        if len(urls) != 1:
            raise ValueError()
        url = urlsplit(urls[0])
        if url.scheme != "file" or url.netloc not in ("", "localhost") or url.query or url.fragment:
            raise ValueError()
        path = Path(unquote(url.path, errors="strict"))
        if not path.is_absolute() or path.is_symlink() or not path.is_file():
            raise ValueError()
        stat = path.stat()
        token = hashlib.blake2s(os.fsencode(path) + str((stat.st_dev, stat.st_ino, stat.st_mtime_ns,
                                                        stat.st_size)).encode(), digest_size=16).hexdigest()
        return path, token
    except (ValueError, OSError, sp.SubprocessError):
        raise ValueError("Copia un solo archivo local en Tanatl con Ctrl + C.") from None


def _browse(key):
    if not shutil.which("tanatl"):
        raise ValueError("Instala Tanatl para explorar el teléfono.")
    _device(key, "--mount", timeout=20)
    for _ in range(6):
        mount = Path(_device(key, "--get-mount-point"))
        if mount.is_absolute() and mount != Path("/") and mount.is_dir():
            sp.Popen(["tanatl", str(mount)], start_new_session=True, stdin=sp.DEVNULL,
                     stdout=sp.DEVNULL, stderr=sp.DEVNULL)
            return {"close": True}
        time.sleep(.45)
    raise ValueError("En el teléfono, activa el acceso a archivos y elige una carpeta en KDE Connect.")


def _pick_and_share(key):
    _check(key)
    name = _name(key)
    title = "Enviar a " + name
    if shutil.which("kdialog"):
        cmd = ["kdialog", "--title", title, "--getopenfilename", str(Path.home())]
    elif shutil.which("zenity"):
        cmd = ["zenity", "--file-selection", "--title=" + title]
    else:
        raise ValueError("Copia el archivo en Tanatl o instala KDialog.")
    chosen = sp.run(cmd, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.DEVNULL)
    if chosen.returncode or not chosen.stdout:
        return {}
    path = Path(os.fsdecode(chosen.stdout.removesuffix(b"\n")))
    if not path.is_absolute() or not path.is_file() or path.is_symlink():
        raise ValueError("Elige un archivo local disponible.")
    _device(key, "--share", str(path))
    return {"message": "Se solicitó el envío a " + name}


def handle(args):
    match args:
        case ["status", *rest]:
            devices = [{"id": key, "name": _name(key)} for key in _available()]
            return {"devices": devices, "kde": bool(shutil.which("kdeconnect-cli")),
                    "pair": bool(shutil.which("kdeconnect-app")), "tanatl": bool(shutil.which("tanatl")),
                    "picker": bool(shutil.which("kdialog") or shutil.which("zenity")),
                    "capture": history.resolve(rest[0]).name if rest and rest[0] else ""}
        case ["copied"] if not LAB:
            path, token = _from_clipboard()
            return {"file": path.name, "token": token}
        case ["pick", key] if not LAB:
            return _pick_and_share(key)
        case ["browse", key] if not LAB:
            return _browse(key)
        case ["ring", key]:
            _device(key, "--ring")
            return {"message": "Timbre solicitado en el teléfono"}
        case ["clipboard", key]:
            _device(key, "--send-clipboard")
            return {"message": "Se solicitó compartir el portapapeles"}
        case ["capture", key, token] if not LAB:
            _device(key, "--share", str(history.resolve(token)))
        case ["file", key, token] if not LAB:
            path, now = _from_clipboard()
            if token != now:
                raise ValueError("El archivo cambió. Vuelve a seleccionarlo.")
            _device(key, "--share", str(path))
        case _:
            raise ValueError("Acción de teléfono no disponible.")
    return {"message": "Solicitud de envío entregada a KDE Connect", "sent": True}
