#!/usr/bin/python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Ejercita el protocolo del agente y el CLI en un bus sin hardware."""
import json
import os
from pathlib import Path
import queue
import select
import subprocess
import sys
import threading
import unittest

ROOT = Path(__file__).resolve().parents[1]
if __name__ == "__main__" and sys.argv[1:] != ["--isolated"]:
    env = dict(os.environ, DBUS_SYSTEM_BUS_ADDRESS="unix:path=/nonexistent")
    sys.exit(subprocess.call(["dbus-run-session", "--", sys.executable, "-B", __file__, "--isolated"], env=env))

from gi.repository import Gio, GLib

sys.path.insert(0, str(ROOT / "bin"))
import xiuh.bluetooth as bt

HCI = "/org/bluez/hci0"
DEVICE = HCI + "/dev_02_00_00_00_00_01"
AGENT = "org.bluez.Agent1"
API = """<node>
<interface name="org.bluez.AgentManager1">
<method name="RegisterAgent"><arg type="o"/><arg type="s"/></method>
<method name="UnregisterAgent"><arg type="o"/></method></interface>
<interface name="org.bluez.Device1"><method name="Connect"/><method name="Disconnect"/>
<method name="Pair"/><method name="CancelPairing"/>
<property name="Alias" type="s" access="readwrite"/>
<property name="Trusted" type="b" access="readwrite"/>
<property name="Blocked" type="b" access="readwrite"/></interface>
<interface name="org.bluez.Adapter1"><method name="StartDiscovery"/><method name="StopDiscovery"/>
<method name="RemoveDevice"><arg type="o"/></method>
<property name="Powered" type="b" access="readwrite"/></interface></node>"""


class BlueZ(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        result = cls.bus.call_sync(
            "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
            GLib.Variant("(su)", ("org.bluez", 4)), None, Gio.DBusCallFlags.NONE, 2000, None)
        assert result.unpack()[0] == 1
        cls.info = Gio.DBusNodeInfo.new_for_xml(API)
        for path, iface in zip(("/org/bluez", DEVICE, HCI), cls.info.interfaces):
            cls.bus.register_object(path, iface, cls.method, None, cls.set_property)
        cls.loop = GLib.MainLoop()
        cls.thread = threading.Thread(target=cls.loop.run, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.loop.quit()
        cls.thread.join(timeout=2)

    def setUp(self):
        cls = type(self)
        cls.calls = queue.Queue()
        cls.pair = None
        cls.agent = None

    @classmethod
    def set_property(cls, bus, sender, path, interface, key, value):
        cls.calls.put((key, (value.unpack(),)))
        return True

    @classmethod
    def method(cls, bus, sender, path, interface, method, args, invocation):
        if method == "RegisterAgent":
            cls.agent = sender
        if method == "Pair":
            if cls.agent != sender:
                invocation.return_dbus_error("org.bluez.Error.Rejected", "Denied")
                return
            cls.pair = invocation
        else:
            if method == "CancelPairing" and cls.pair:
                cls.pair.return_dbus_error("org.bluez.Error.AuthenticationCanceled", "Canceled")
            invocation.return_value(None)
        cls.calls.put((method, args.unpack()))

    def start(self, action="pair", path=DEVICE):
        env = dict(os.environ, DBUS_SYSTEM_BUS_ADDRESS=os.environ["DBUS_SESSION_BUS_ADDRESS"],
                   XDG_RUNTIME_DIR=os.environ["TEST_DIR"], XIUH_LAB="0")
        self.proc = subprocess.Popen(
            [sys.executable, "-B", ROOT / "bin/xiuhcoatl", "bluetooth", action, path],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=env)
        self.addCleanup(self.close, self.proc)
        if action == "pair":
            self.expect("RegisterAgent", bt.AGENT, "KeyboardDisplay")
            self.expect("Pair")

    @staticmethod
    def close(proc):
        if proc.poll() is None:
            proc.kill()
            proc.wait(timeout=3)
        for stream in (proc.stdout, proc.stdin, proc.stderr):
            stream.close()

    def expect(self, name, *args):
        self.assertEqual(self.calls.get(timeout=4), (name, args))

    def event(self, name):
        self.assertTrue(select.select([self.proc.stdout], [], [], 4)[0], name)
        line = self.proc.stdout.readline()
        if not line:
            self.fail(self.proc.stderr.read().decode())
        msg = json.loads(line)
        self.assertEqual(msg["event"], name)
        return msg

    def request(self, method, *args):
        results = queue.Queue()
        def done(bus, result):
            try:
                results.put(bus.call_finish(result).unpack())
            except GLib.Error as err:
                results.put(bt.error_code(err))
        self.bus.call(self.agent, bt.AGENT, AGENT, method,
                      GLib.Variant("(" + bt.REQUESTS[method][0] + ")", args), None,
                      Gio.DBusCallFlags.NONE, 4000, None, done)
        return results

    def answer(self, msg, **params):
        data = dict(id=msg["id"], accept=True)
        data.update(params)
        self.proc.stdin.write((json.dumps(data) + "\n").encode())

    def finish(self):
        self.pair.return_value(None)
        self.expect("UnregisterAgent", bt.AGENT)
        self.event("done")
        self.assertEqual(self.proc.wait(timeout=3), 0)
        self.assertEqual(self.proc.stderr.read(), b"")

    def test_operations(self):
        for action, path, method, args in (
            ("on", HCI, "Powered", (True,)), ("off", HCI, "Powered", (False,)),
            ("connect", DEVICE, "Connect", ()), ("disconnect", DEVICE, "Disconnect", ()),
            ("forget", DEVICE, "RemoveDevice", (DEVICE,)),
            ("trust", DEVICE, "Trusted", (True,)), ("untrust", DEVICE, "Trusted", (False,)),
            ("unblock", DEVICE, "Blocked", (False,)),
        ):
            self.start(action, path)
            self.expect(method, *args)
            self.event("done")
            self.assertEqual(self.proc.wait(timeout=3), 0)

    def test_alias(self):
        self.start("rename")
        self.proc.stdin.write(b'"   Mi rat\\u00f3n & teclado   "\n')
        self.expect("Alias", "Mi ratón & teclado")
        self.event("done")
        self.assertEqual(self.proc.wait(timeout=3), 0)
        for name in ("   ", "a"*49, "texto\u202eoculto", "hola\nmundo", None):
            self.start("rename")
            self.proc.stdin.write((json.dumps(name)+"\n").encode())
            self.event("error")
            self.assertEqual(self.proc.wait(timeout=3), 1)
            self.assertTrue(self.calls.empty())

    def test_scan(self):
        self.start("scan", HCI)
        self.expect("StartDiscovery")
        self.event("scanning")
        self.proc.stdin.write(b"{}\n")
        self.expect("StopDiscovery")
        self.event("done")
        self.assertEqual(self.proc.wait(timeout=3), 0)
        self.assertTrue(self.calls.empty())

    def test_confirm_and_pin(self):
        self.start()
        for method, extra, code, expected in (
            ("RequestConfirmation", (31,), "", ()),
            ("RequestPasskey", (), "0042", (42,)),
            ("RequestPinCode", (), "0B74", ("0B74",)),
            ("RequestAuthorization", (), "", ()),
            ("AuthorizeService", ("0000110b-0000-1000-8000-00805f9b34fb",), "", ()),
        ):
            result = self.request(method, DEVICE, *extra)
            msg = self.event("prompt")
            if method == "RequestConfirmation":
                self.assertEqual(msg["code"], "000031")
            self.assertEqual(msg["kind"], method)
            self.assertTrue(result.empty())
            self.answer(msg, code=code)
            self.assertEqual(result.get(timeout=4), expected)
            self.event("waiting")
        self.finish()

    def test_display(self):
        self.start()
        for method, args in (("DisplayPinCode", ("1034",)), ("DisplayPasskey", (340, 2))):
            result = self.request(method, DEVICE, *args)
            msg = self.event("prompt")
            self.assertEqual(msg["code"], "1034" if method == "DisplayPinCode" else "000340")
            self.assertEqual(result.get(timeout=4), ())
        self.finish()

    def test_refuse(self):
        for invalid in (dict(accept=False), dict(id=2), dict(code="1234567"), dict(code="-1"), dict(code="")):
            self.start()
            result = self.request("RequestPasskey", DEVICE)
            self.answer(self.event("prompt"), **invalid)
            self.assertEqual(result.get(timeout=4), "Rejected")
            self.expect("CancelPairing")
            self.expect("UnregisterAgent", bt.AGENT)
            self.assertEqual(self.proc.wait(timeout=3), 1)

    def test_other_device_and_close(self):
        self.start()
        result = self.request("RequestAuthorization", DEVICE[:-1]+"9")
        self.assertEqual(result.get(timeout=4), "Rejected")
        result = self.request("RequestAuthorization", DEVICE)
        self.event("prompt")
        self.proc.stdin.close()
        self.assertEqual(result.get(timeout=4), "Rejected")
        self.expect("CancelPairing")
        self.expect("UnregisterAgent", bt.AGENT)
        self.assertEqual(self.proc.wait(timeout=3), 1)

    def test_paths(self):
        for action, path in (("pair", HCI), ("on", DEVICE), ("arbitrary", DEVICE), ("pair", DEVICE+"\n"),
                             ("connect", "/org/bluez/hci0/user"), ("scan", HCI+"/../hci1")):
            self.assertFalse(bt.valid(action, path))


if __name__ == "__main__":
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        os.environ["TEST_DIR"] = tmp
        unittest.main(argv=[__file__], verbosity=2)
