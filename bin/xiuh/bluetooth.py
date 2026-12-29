# SPDX-License-Identifier: GPL-3.0-or-later
"""Una operación de BlueZ por proceso. El agente solo atiende su propia vinculación."""
import json
import os
import re
import select
import signal
import sys
import unicodedata

from gi.repository import Gio, GLib

ADAPTER = r"/org/bluez/hci[0-9]+"
DEVICE = ADAPTER + r"/dev_[a-fA-F0-9]{2}(?:_[a-fA-F0-9]{2}){5}"
AGENT = "/org/dvg/Xiuhcoatl/Agent"
MANAGER = "org.bluez.AgentManager1"
RADIO = "org.bluez.Adapter1"
EQUIPMENT = "org.bluez.Device1"
REQUESTS = {
    "Release": ("", ""), "Cancel": ("", ""),
    "RequestPinCode": ("o", "s"), "RequestPasskey": ("o", "u"),
    "DisplayPinCode": ("os", ""), "DisplayPasskey": ("ouq", ""),
    "RequestConfirmation": ("ou", ""), "RequestAuthorization": ("o", ""),
    "AuthorizeService": ("os", ""),
}


def agent_xml():
    methods = []
    for name, (inputs, outputs) in REQUESTS.items():
        args = "".join(f'<arg direction="in" type="{c}"/>' for c in inputs)
        args += "".join(f'<arg direction="out" type="{c}"/>' for c in outputs)
        methods.append(f'<method name="{name}">{args}</method>')
    return '<node><interface name="org.bluez.Agent1">' + "".join(methods) + "</interface></node>"


def emit(event, **fields):
    print(json.dumps(dict(event=event, **fields), ensure_ascii=True), flush=True)


def error_code(err):
    name = Gio.DBusError.get_remote_error(err) or ""
    return name.rsplit(".", 1)[-1] or "Unavailable"


def valid(action, path):
    if action in ("scan", "on", "off"):
        return bool(re.fullmatch(ADAPTER, path))
    return action in ("connect", "disconnect", "forget", "pair", "rename", "trust", "untrust", "unblock") \
        and bool(re.fullmatch(DEVICE, path))


def read_alias(stream):
    if not select.select([stream], [], [], 5)[0]:
        raise ValueError()
    value = json.loads(stream.readline(512))
    if not isinstance(value, str):
        raise ValueError()
    value = value.strip()
    if not 1 <= len(value) <= 48 or not value.isprintable():
        raise ValueError()
    return unicodedata.normalize("NFC", value)


class Operation:
    def __init__(self, bus, path):
        self.bus = bus
        self.path = path
        self.loop = GLib.MainLoop()
        self.owner = bus.call_sync(
            "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
            "GetNameOwner", GLib.Variant("(s)", ("org.bluez",)), None,
            Gio.DBusCallFlags.NONE, 3000, None,
        ).unpack()[0]
        self.pending = None
        self.sequence = 0
        self.result = "Canceled"
        self.buffer = b""

    def call(self, path, iface, method, params=None, timeout=5000):
        self.bus.call_sync(self.owner, path, iface, method, params, None,
                           Gio.DBusCallFlags.NONE, timeout, None)

    def perform(self, action):
        if action in ("on", "off"):
            self.call(self.path, "org.freedesktop.DBus.Properties", "Set",
                      GLib.Variant("(ssv)", (RADIO, "Powered", GLib.Variant("b", action == "on"))))
        elif action in ("rename", "trust", "untrust", "unblock"):
            if action == "rename":
                key, value = "Alias", GLib.Variant("s", read_alias(sys.stdin.buffer))
            elif action == "unblock":
                key, value = "Blocked", GLib.Variant("b", False)
            else:
                key, value = "Trusted", GLib.Variant("b", action == "trust")
            self.call(self.path, "org.freedesktop.DBus.Properties", "Set",
                      GLib.Variant("(ssv)", (EQUIPMENT, key, value)))
        elif action == "forget":
            self.call(self.path.rsplit("/", 1)[0], RADIO, "RemoveDevice",
                      GLib.Variant("(o)", (self.path,)))
        elif action in ("connect", "disconnect"):
            self.call(self.path, EQUIPMENT, action.capitalize(), timeout=30000)
        elif action == "scan":
            # BlueZ asocia el descubrimiento a nuestra conexión, incluso si otra
            # aplicación ya está buscando. Nunca modificamos Discoverable/Pairable.
            self.call(self.path, RADIO, "StartDiscovery")
            try:
                emit("scanning")
                self.wait(30000)
            finally:
                self.call(self.path, RADIO, "StopDiscovery")
        elif action == "pair":
            return self.pair()
        return ""

    def wait(self, ms):
        def stop(*_):
            self.loop.quit()
            return False
        GLib.timeout_add(ms, stop)
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, stop)
        GLib.io_add_watch(0, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read)
        self.loop.run()

    def read(self, fd, condition):
        data = os.read(fd, 512)
        self.buffer += data
        if not data or len(self.buffer) > 1024:
            self.loop.quit()
            return False
        while b"\n" in self.buffer:
            line, self.buffer = self.buffer.split(b"\n", 1)
            try:
                answer = json.loads(line)
            except (ValueError, UnicodeError):
                answer = None
            if not self.reply(answer):
                self.loop.quit()
                return False
        return True

    def reject(self):
        if self.pending:
            self.pending[0].return_dbus_error("org.bluez.Error.Rejected", "Rejected")
            self.pending = None

    def reply(self, answer):
        if (not self.pending or not isinstance(answer, dict) or answer.get("accept") is not True
                or answer.get("id") != self.sequence):
            self.reject()
            return False
        invocation, method = self.pending
        code = answer.get("code", "")
        value = None
        if method == "RequestPasskey":
            if not isinstance(code, str) or not re.fullmatch(r"[0-9]{1,6}", code):
                self.reject()
                return False
            value = GLib.Variant("(u)", (int(code),))
        elif method == "RequestPinCode":
            if not isinstance(code, str) or not re.fullmatch(r"[ -~]{1,16}", code):
                self.reject()
                return False
            value = GLib.Variant("(s)", (code,))
        self.pending = None
        invocation.return_value(value)
        emit("waiting")
        return True

    def agent_call(self, bus, sender, path, interface, method, params, invocation):
        args = params.unpack()
        if sender != self.owner or (args and args[0] != self.path):
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Rejected")
            return
        if method in ("Release", "Cancel"):
            self.reject()
            invocation.return_value(None)
            self.loop.quit()
            return
        if self.pending:
            invocation.return_dbus_error("org.bluez.Error.InProgress", "Busy")
            return
        self.sequence += 1
        code = ""
        if method in ("RequestConfirmation", "DisplayPasskey"):
            code = f"{args[1]:06d}"
        elif method == "DisplayPinCode":
            code = args[1]
        if method.startswith("Display"):
            invocation.return_value(None)
        else:
            self.pending = (invocation, method)
        emit("prompt", kind=method, id=self.sequence, code=code,
             entered=args[2] if method == "DisplayPasskey" else 0,
             service=args[1] if method == "AuthorizeService" else "")

    def pair(self):
        info = Gio.DBusNodeInfo.new_for_xml(agent_xml())
        obj = self.bus.register_object(AGENT, info.interfaces[0], self.agent_call, None, None)
        self.call("/org/bluez", MANAGER, "RegisterAgent", GLib.Variant("(os)", (AGENT, "KeyboardDisplay")))
        finished = False

        def paired(bus, result):
            nonlocal finished
            finished = True
            try:
                bus.call_finish(result)
                self.result = ""
            except GLib.Error as err:
                self.result = error_code(err)
            self.loop.quit()

        try:
            self.bus.call(self.owner, self.path, EQUIPMENT, "Pair", None, None,
                          Gio.DBusCallFlags.NONE, 95000, None, paired)
            self.wait(90000)
        finally:
            self.reject()
            if not finished:
                try:
                    self.call(self.path, EQUIPMENT, "CancelPairing", timeout=2000)
                except GLib.Error:
                    pass
            self.call("/org/bluez", MANAGER, "UnregisterAgent", GLib.Variant("(o)", (AGENT,)))
            self.bus.unregister_object(obj)
        return self.result


def main(args):
    if len(args) != 2 or not valid(*args) or os.geteuid() == 0 or os.getenv("XIUH_LAB") == "1":
        emit("error", reason="NotAuthorized")
        return 1
    action, path = args
    try:
        error = Operation(Gio.bus_get_sync(Gio.BusType.SYSTEM, None), path).perform(action)
    except GLib.Error as err:
        error = error_code(err)
    except (OSError, ValueError):
        error = "Unavailable"
    if error:
        emit("error", reason=error)
        return 1
    emit("done")
    return 0
