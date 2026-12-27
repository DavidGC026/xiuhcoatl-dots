# SPDX-License-Identifier: GPL-3.0-or-later
"""Read-only bridge to DVG Software's isolated update checker."""
import datetime as dt
import fcntl
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

BACKEND = Path("/usr/lib/dvg-software/backend.py")
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "xiuhcoatl"


def normalize(report):
    if not isinstance(report, dict) or report.get("ok") is not True:
        raise ValueError("No se pudieron consultar los repositorios. Revisa tu conexión.")
    result = {"checkedAt": str(report.get("checkedAt", ""))[:40],
              "warning": str(report.get("warning", ""))[:260]}
    for key in ("updates", "packages"):
        if not isinstance(report.get(key), list):
            raise ValueError("El informe de DVG Software está incompleto.")
        rows = []
        for item in report[key]:
            if not isinstance(item, dict) or not item.get("name") or not item.get("available"):
                continue
            row = {name: str(item.get(name, ""))[:160] for name in ("name", "installed", "available")}
            row["notes"] = str(item.get("notes", ""))[:4800]
            rows.append(row)
        result[key] = rows
    published = {p["name"] for p in result["packages"]}
    result["updates"].sort(key=lambda row: (row["name"] not in published, row["name"]))
    return result


def handle(args):
    if args not in (["cached"], ["check"], ["auto"]):
        raise ValueError("Elige consultar el informe o buscar actualizaciones.")
    available = BACKEND.is_file() and bool(shutil.which("checkupdates"))
    view = {"available": available, "gui": bool(shutil.which("dvg-software"))}
    if not available:
        return {**view, "warning": "Instala dvg-software y pacman-contrib para consultar el repositorio."}
    CACHE.mkdir(mode=0o700, exist_ok=True, parents=True)
    path = CACHE / "actualizaciones.json"
    try:
        cached = json.loads(path.read_text())
        age = dt.datetime.now().timestamp() - path.stat().st_mtime
        if not isinstance(cached, dict) or not isinstance(cached.get("updates"), list):
            raise ValueError()
    except (ValueError, OSError):
        cached, age = {}, float("inf")
    if (args == ["cached"] or args == ["auto"] and 0 <= age < 6*3600
            or os.getenv("XIUH_LAB") == "1"):
        return {**cached, **view}
    with (CACHE / "actualizaciones.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return {**cached, **view, "warning": "Hay una consulta en curso. Vuelve a intentarlo en un momento."}
        try:
            check = subprocess.run(["/usr/bin/python3", "-B", "-E", "-s", str(BACKEND), "--updates"],
                                   timeout=345, capture_output=True, check=True)
            report = normalize(json.loads(check.stdout))
        except (ValueError, OSError, subprocess.SubprocessError):
            return {**cached, **view, "warning": "Sin conexión con el repositorio. Los datos pueden estar desactualizados."}
        with tempfile.NamedTemporaryFile(mode="w", dir=CACHE, delete=False) as f:
            json.dump(report, f)
        os.replace(f.name, path)
        return {**report, **view}
