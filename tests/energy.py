import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "bin"))
from xiuh import energy

LISTING = """  performance:
    CpuDriver:\tintel_pstate
    Degraded:   yes (high-operating-temperature)

* balanced:
    CpuDriver:\tintel_pstate
    PlatformDriver:\tplatform_profile

  power-saver:
    CpuDriver:\tintel_pstate
"""


class Base(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "con espacios"
        self.root.mkdir()
        self.which = self.patch(energy.shutil, "which", return_value=None)
        self.run_ = self.patch(energy.subprocess, "run", side_effect=AssertionError("Proceso inesperado"))
        self.patch(energy, "SUPPLY", self.root)
        env = mock.patch.dict(energy.os.environ, {"XIUH_LAB": "0"})
        env.start()
        self.addCleanup(env.stop)

    def patch(self, *args, **kwargs):
        patcher = mock.patch.object(*args, **kwargs)
        self.addCleanup(patcher.stop)
        return patcher.start()

    def supply(self, name, **values):
        node = self.root / name
        node.mkdir()
        for key, value in values.items():
            (node / key).write_text(f"{value}\n")

    def battery(self, name="BAT0", **values):
        self.supply(name, **{"type": "Battery", "present": 1, "status": "Discharging", **values})

    def tool(self, listing=LISTING, active="balanced", fail=()):
        """Simula powerprofilesctl con estado propio."""
        self.which.return_value = "/usr/bin/powerprofilesctl"
        state = {"active": active}

        def run(command, **kwargs):
            self.assertLessEqual(kwargs["timeout"], 5)
            action = command[1]
            if action in fail:
                return subprocess.CompletedProcess(command, 1, "", "error privado")
            if action == "set":
                state["active"] = command[2]
            text = listing.replace("* ", "  ").replace(f"  {state['active']}:", f"* {state['active']}:")
            return subprocess.CompletedProcess(command, 0, {"list": text, "get": state["active"]}.get(action, ""), "")

        self.run_.side_effect = run

    def actions(self):
        return [call.args[0][1] for call in self.run_.call_args_list]


class Battery(Base):
    def status(self):
        return energy.handle(["status"])

    def test_energy_units(self):
        self.battery(capacity=50, energy_now=20_000_000, energy_full=40_000_000,
                     energy_full_design=50_000_000, power_now=10_000_000, cycle_count=203)
        self.supply("AC", type="Mains", online=0)
        data = self.status()
        self.assertEqual((data["level"], data["health"], data["power"], data["minutes"]), (50, 80, 10.0, 120))
        self.assertEqual((data["full"], data["design"]), (40.0, 50.0))
        self.assertEqual((data["state"], data["ac"], data["packs"][0]["cycles"]), ("discharging", False, 203))

    def test_charge_units_and_negative_current(self):
        self.battery(charge_now=2_000_000, charge_full=4_000_000, charge_full_design=5_000_000,
                     voltage_now=12_000_000, voltage_min_design=10_000_000, current_now=-1_000_000)
        data = self.status()
        self.assertEqual((data["level"], data["health"], data["power"]), (50, 80, 12.0))
        self.assertEqual((data["full"], data["minutes"]), (40.0, 120))

    def test_charge_without_voltage_keeps_ratios(self):
        self.battery(charge_now=2_000_000, charge_full=4_000_000, charge_full_design=5_000_000,
                     current_now=1_000_000)
        data = self.status()
        self.assertEqual((data["level"], data["health"], data["minutes"]), (50, 80, 120))
        self.assertIsNone(data["power"])
        self.assertIsNone(data["full"])

    def test_charging_respects_limit(self):
        self.battery(status="Charging", capacity=50, energy_now=20_000_000, energy_full=40_000_000,
                     power_now=12_000_000, charge_control_end_threshold=80)
        data = self.status()
        self.assertEqual((data["state"], data["ac"], data["limit"], data["minutes"]), ("charging", True, 80, 60))
        self.assertIsNone(data["health"])

    def test_two_packs_are_weighted(self):
        self.battery("BAT0", status="Not charging", capacity=100, energy_now=20_000_000, energy_full=20_000_000,
                     energy_full_design=20_000_000, power_now=0)
        self.battery("BAT1", capacity=25, energy_now=15_000_000, energy_full=60_000_000,
                     energy_full_design=80_000_000, power_now=7_000_000)
        data = self.status()
        self.assertEqual((data["state"], data["level"], data["health"], data["minutes"]), ("discharging", 44, 80, 300))
        self.assertEqual([pack["level"] for pack in data["packs"]], [100, 25])

    def test_without_battery(self):
        self.supply("AC", type="Mains", online=1)
        self.supply("raton", type="Battery", scope="Device", capacity=40)
        self.battery("BAT1", present=0)
        data = self.status()
        self.assertEqual((data["battery"], data["state"], data["level"], data["ac"]), (False, "none", None, True))

    def test_missing_folder(self):
        with mock.patch.object(energy, "SUPPLY", self.root / "nada"):
            data = self.status()
        self.assertFalse(data["battery"])
        self.assertIsNone(data["ac"])

    def test_corrupt_values(self):
        self.battery(status="???", capacity="", energy_now="abc", energy_full=0, energy_full_design=0, cycle_count=0)
        data = self.status()
        self.assertEqual((data["battery"], data["state"]), (True, "unknown"))
        for key in ("level", "health", "power", "minutes", "full"):
            self.assertIsNone(data[key], key)
        self.assertIsNone(data["packs"][0]["cycles"])

    def test_plugged_and_full(self):
        self.battery(status="Not charging", capacity=80)
        self.supply("ucsi", type="USB", online=1)
        self.assertEqual(self.status()["state"], "plugged")
        (self.root / "BAT0/status").write_text("Full")
        self.assertEqual(self.status()["state"], "full")

    def test_health_bounds(self):
        self.battery(capacity=90, energy_full=52_000_000, energy_full_design=50_000_000)
        self.assertEqual(self.status()["health"], 100)
        (self.root / "BAT0/energy_full_design").write_text("50000")
        self.assertIsNone(self.status()["health"])


class Profiles(Base):
    def test_missing_tool(self):
        self.assertEqual(energy.handle(["status"])["profiles"]["state"], "missing")
        with self.assertRaises(ValueError):
            energy.handle(["set", "balanced"])
        self.run_.assert_not_called()

    def test_listing(self):
        self.tool()
        data = energy.handle(["status"])["profiles"]
        self.assertEqual((data["state"], data["active"]), ("ready", "balanced"))
        self.assertEqual([item["id"] for item in data["items"]], list(energy.PROFILES))
        self.assertEqual([item["degraded"] for item in data["items"]], [False, False, True])
        self.assertEqual(data["items"][2]["reason"], "temperatura alta")
        self.assertEqual(self.actions(), ["list"])

    def test_unavailable_profile_and_get(self):
        self.tool("  balanced:\n    CpuDriver:\tx\n\n  power-saver:\n", active="otro")
        data = energy.handle(["status"])["profiles"]
        self.assertFalse(data["items"][2]["available"])
        self.assertEqual(data["active"], "otro")
        self.assertEqual(self.actions(), ["list", "get"])

    def test_service_down(self):
        self.tool(fail=("list",))
        self.assertEqual(energy.handle(["status"])["profiles"]["state"], "offline")
        self.run_.side_effect = subprocess.TimeoutExpired("powerprofilesctl", 3)
        self.assertEqual(energy.handle(["status"])["profiles"]["state"], "offline")

    def test_set(self):
        self.tool()
        self.assertEqual(energy.handle(["set", "performance"])["profiles"]["active"], "performance")
        self.assertEqual(self.actions(), ["set", "list"])

    def test_set_failure_hides_details(self):
        self.tool(fail=("set",))
        with self.assertRaises(ValueError) as caught:
            energy.handle(["set", "performance"])
        self.assertNotIn("privado", str(caught.exception))

    def test_lab_only_reads(self):
        self.tool()
        with mock.patch.dict(energy.os.environ, {"XIUH_LAB": "1"}):
            self.assertEqual(energy.handle(["status"])["profiles"]["state"], "ready")
            with self.assertRaises(ValueError):
                energy.handle(["set", "performance"])
        self.assertNotIn("set", self.actions())

    def test_invalid_requests(self):
        self.tool()
        for args in ([], ["set"], ["set", "--help"], ["set", "balanced", "x"], ["otro"]):
            with self.subTest(args=args), self.assertRaises(ValueError):
                energy.handle(args)
        self.run_.assert_not_called()


if __name__ == "__main__":
    unittest.main()
