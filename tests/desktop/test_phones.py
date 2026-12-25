"""Pruebas aisladas: adb, scrcpy y KDE Connect siempre son simulados."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("phones", ROOT / "src/scripts/desktop/phones.py")
phones = importlib.util.module_from_spec(spec)
spec.loader.exec_module(phones)

BATTERY = "Current Battery Service state:\n  AC powered: false\n  status: 3\n  level: 45\n  scale: 100\n"
DEVICES = """* daemon started successfully
List of devices attached
192.168.1.9:5555       unauthorized product:karat model:AFTKM device:karat transport_id:6
adb-ABC (2)._adb-tls-connect._tcp device product:x model:POCO_F9 device:y transport_id:7
ABC                    device usb:1-2 product:x model:POCO_F9 device:y transport_id:8
"""


def probe_output(serial="ABC", market="POCO F9 Pro", name="Mi POCO", ip="192.168.1.20"):
    return "\n@@\n".join([serial, market, "2607", "17", name, f"1: lo    inet 127.0.0.1/8\n2: wlan0    inet {ip}/24", BATTERY])


def adb_row(serial="192.168.1.20:4000", state="device", names=("POCO F9 Pro",), ips=("192.168.1.20",), battery=None):
    return {"serial": serial, "state": state, "via": "Wi-Fi", "model": names[0], "key": serial, "names": list(names), "ips": list(ips), "android": "17", "battery": battery}


def kde_row(identifier="kde1", name="Otro", ips=(), paired=True, reachable=True, plugins=("share", "sftp", "findmyphone"), battery=None, requested=False, key=""):
    return {"id": identifier, "name": name, "paired": paired, "reachable": reachable, "requested": requested, "key": key, "ips": list(ips), "plugins": list(plugins), "battery": battery}


class Reading(unittest.TestCase):
    def test_devices_with_spaces_and_connection_kind(self):
        rows = phones.parse_devices(DEVICES)
        self.assertEqual([(r["serial"], r["state"], r["via"]) for r in rows], [("192.168.1.9:5555", "unauthorized", "Wi-Fi"), ("adb-ABC (2)._adb-tls-connect._tcp", "device", "Wi-Fi"), ("ABC", "device", "USB")])
        self.assertEqual(rows[2]["model"], "POCO F9")

    def test_battery(self):
        self.assertEqual(phones.parse_battery(BATTERY), {"level": 45, "charging": False})
        self.assertIsNone(phones.parse_battery("sin datos"))

    def test_same_phone_by_cable_and_wifi_appears_once(self):
        def fake(args, *_, **__):
            return 0, DEVICES if args[1] == "devices" else probe_output()
        with patch.object(phones, "run", fake), patch.object(phones, "adb_running", return_value=True), patch.object(phones.shutil, "which", return_value="/bin/x"):
            _, rows = phones.adb_phones()
        self.assertEqual([(r["serial"], r["state"]) for r in rows], [("ABC", "device"), ("192.168.1.9:5555", "unauthorized")])
        self.assertEqual(rows[0]["ips"], ["192.168.1.20"])

    def test_status_never_starts_services(self):
        calls = []
        with patch.object(phones, "run", lambda args, *_, **__: calls.append(args) or (1, "")), patch.object(phones, "adb_running", return_value=False), patch.object(phones.shutil, "which", return_value="/bin/x"):
            result = phones.status()
        self.assertEqual(result["phones"], [])
        self.assertFalse([c for c in calls if c[0] == "adb"])
        self.assertTrue(all("--auto-start=no" in c for c in calls if c[0] == "busctl"))

    def test_status_hides_serials(self):
        with patch.object(phones, "adb_phones", return_value=({"message": ""}, [adb_row("SERIAL-SECRETO")])), patch.object(phones, "kde_phones", return_value=({"message": ""}, [kde_row("id_kde_secreto")])):
            self.assertNotIn("SECRETO", str(phones.status()).upper())


class Merging(unittest.TestCase):
    def test_joins_by_address_and_prefers_kde_battery(self):
        rows = phones.merge([adb_row(battery={"level": 45, "charging": False})], [kde_row(ips=["192.168.1.20"], battery={"level": 46, "charging": True})])
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["battery"]["level"], 46)
        self.assertTrue(rows[0]["can"]["ring"] and rows[0]["can"]["browse"] and rows[0]["can"]["send"])

    def test_joins_by_unique_name_only(self):
        self.assertEqual(len(phones.merge([adb_row()], [kde_row(name="poco f9 pro")])), 1)
        twins = [adb_row("A", ips=()), adb_row("B", ips=())]
        self.assertEqual(len(phones.merge(twins, [kde_row(name="POCO F9 Pro")])), 3)

    def test_unauthorized_phone_has_no_actions(self):
        row = phones.merge([adb_row(state="unauthorized")], [])[0]
        self.assertFalse(any(row["can"].values()))
        self.assertIn("Acepta", row["detail"])

    def test_unpaired_kde_phone_can_only_link(self):
        row = phones.merge([], [kde_row(paired=False, plugins=())])[0]
        self.assertEqual([k for k, v in row["can"].items() if v], ["link"])
        waiting = phones.merge([], [kde_row(paired=False, requested=True, key="1A2B")])[0]
        self.assertIn("1A2B", waiting["detail"])
        self.assertFalse(waiting["can"]["link"])
        closed = phones.merge([], [kde_row(reachable=False, plugins=())])[0]
        self.assertIn("abre su app", closed["detail"])
        self.assertFalse(any(closed["can"].values()))


class Pairing(unittest.TestCase):
    def test_rejects_bad_code_and_address_without_running_anything(self):
        with patch.object(phones, "run", side_effect=AssertionError("no debe ejecutarse")):
            for code, address in (("12345", ""), ("abcdef", ""), ("123456", "equipo:99"), ("123456", "192.168.1.2"), ("123456", "192.168.1.2:99999"), ("123456", "0.0.0.0:4000"), ("123456", "-s x:1")):
                with self.assertRaises(ValueError):
                    phones.pair_code(code, address)

    def test_code_goes_through_stdin(self):
        calls = []

        def fake(args, timeout=6, text=None):
            calls.append((args, text))
            if args[1] == "mdns":
                return 0, "List of discovered mdns services\nadb-A\t_adb-tls-connect._tcp\t192.168.1.20:4000\n"
            return 0, "Successfully paired to x" if args[1] == "pair" else "connected to 192.168.1.20:4000"
        with patch.object(phones, "run", fake), patch.object(phones.shutil, "which", return_value="/bin/x"):
            result = phones.pair_code("123 456", "192.168.1.20:37000")
        self.assertIn("conectado", result["message"])
        self.assertFalse([a for a, _ in calls if "123456" in a])
        self.assertIn((["adb", "pair", "192.168.1.20:37000"], "123456\n"), calls)

    def test_qr_is_single_use_and_always_removed(self):
        seen, printed = [], []

        def fake(args, timeout=6, text=None):
            if args[0] == "qrencode":
                printed.append(text)
            return 0, ""
        with tempfile.TemporaryDirectory() as folder, patch.dict(phones.os.environ, {"XDG_RUNTIME_DIR": folder}), patch.object(phones, "run", fake), patch.object(phones.shutil, "which", return_value="/bin/x"), patch.object(phones.time, "sleep"):
            for _ in range(2):
                with self.assertRaises(ValueError):
                    phones.pair_qr(lambda v: seen.append(Path(v["qr"]).exists()), wait=0.01)
            self.assertEqual(list(Path(folder).iterdir()), [])
        self.assertEqual(seen, [True, True])
        self.assertTrue(printed[0].startswith("WIFI:T:ADB;S:xiuhcoatl-"))
        self.assertNotEqual(printed[0], printed[1])


    def test_link_shows_key_and_waits_for_the_phone(self):
        seen, answers = [], iter([{"verificationKey": "1A2B"}, {"isPaired": False}, {"isPaired": True}])
        rows = phones.merge([], [kde_row(paired=False, plugins=())])
        with patch.object(phones, "discover", return_value=(rows, [])), patch.object(phones, "kde_call", return_value=[]), patch.object(phones, "kde_props", lambda *_: next(answers)), patch.object(phones.time, "sleep"):
            result = phones.link(rows[0]["id"], seen.append)
        self.assertIn("1A2B", seen[0]["message"])
        self.assertIn("vinculado", result["message"])


class Screen(unittest.TestCase):
    def open(self, answer):
        started, notices = [], []

        class Fake:
            def wait(self, timeout):
                raise phones.subprocess.TimeoutExpired("scrcpy", timeout)
        rows = phones.merge([adb_row()], [])
        rows[0]["can"]["screen"] = True
        with tempfile.TemporaryDirectory() as state, patch.dict(phones.os.environ, {"XDG_STATE_HOME": state}), patch.object(phones, "discover", return_value=(rows, [])), patch.object(phones, "run", return_value=answer), patch.object(phones, "notify", lambda *args: notices.append(args)), patch.object(phones.subprocess, "Popen", lambda args, **_: started.append(args) or Fake()):
            self.assertTrue(phones.screen(rows[0]["id"])["ok"])
        return started[0], notices

    def test_uses_virtual_devices_only_when_touch_is_blocked(self):
        args, notices = self.open((255, "java.lang.SecurityException: ... INJECT_EVENTS permission."))
        self.assertIn("--mouse=uhid", args)
        self.assertEqual(len(notices), 1)
        args, notices = self.open((0, ""))
        self.assertNotIn("--mouse=uhid", args)
        self.assertEqual(notices, [])


class Browsing(unittest.TestCase):
    def test_waits_until_the_folder_exists(self):
        with tempfile.TemporaryDirectory() as root:
            folder, tries = Path(root) / "interno", []

            def later(_):
                tries.append(1)
                if len(tries) == 3:
                    folder.mkdir()
            with patch.object(phones, "kde_call", return_value=[{str(folder): "Interno"}]), patch.object(phones.time, "sleep", later):
                self.assertEqual(phones.shared_folder("kde1"), str(folder))
            self.assertEqual(len(tries), 3)

    def test_gives_up_when_nothing_is_shared(self):
        with patch.object(phones, "kde_call", return_value=[{}]):
            with self.assertRaises(ValueError):
                phones.shared_folder("kde1", wait=0)


class Sending(unittest.TestCase):
    def test_never_overwrites_phone_files(self):
        taken = {"foto.jpg", "foto (1).jpg"}
        self.assertEqual(phones.free_name("Foto.JPG", taken), "Foto (2).JPG")
        self.assertEqual(phones.free_name("Foto.JPG", taken), "Foto (3).JPG")
        self.assertEqual(phones.free_name("nota", taken), "nota")

    def test_failed_push_reports_name_and_removes_only_its_copy(self):
        calls = []

        def fake(args, *_, **__):
            calls.append(args)
            return (1, "") if args[3] == "push" and "b'; x" in args[4] else (0, "a.txt\n")
        with patch.object(phones, "run", fake):
            failed = phones.push("S", [Path("/tmp/a.txt"), Path("/tmp/b'; x.txt")])
        self.assertEqual(failed, ["b'; x.txt"])
        self.assertIn(["adb", "-s", "S", "push", "/tmp/a.txt", "/sdcard/Download/a (1).txt"], calls)
        removed = [c for c in calls if c[-1].startswith("rm")]
        self.assertEqual(len(removed), 1)
        self.assertEqual(phones.shlex.split(removed[0][-1]), ["rm", "-f", "/sdcard/Download/b'; x.txt"])

    def test_rejects_folders_missing_and_relative_paths(self):
        with tempfile.TemporaryDirectory() as folder:
            for paths in ([], [folder], [folder + "/no"], ["relativo.txt"]):
                with self.assertRaises(ValueError):
                    phones.checked(paths)

    def test_worker_always_notifies_failures(self):
        notices = []
        with patch.object(phones, "discover", return_value=([], [])), patch.object(phones, "notify", lambda *args: notices.append(args)):
            phones.send_worker("otro", [__file__])
            phones.send_worker("otro", ["/no/existe"])
        self.assertEqual([n[2] for n in notices], [True, True])

    def test_actions_only_for_known_phones(self):
        with patch.object(phones, "discover", return_value=(phones.merge([adb_row(state="offline")], []), [])), patch.object(phones.subprocess, "Popen", side_effect=AssertionError("no debe abrirse")):
            known = phones.discover()[0][0]["id"]
            for identifier in ("otro", known):
                with self.assertRaises(ValueError):
                    phones.screen(identifier)


if __name__ == "__main__":
    unittest.main()
