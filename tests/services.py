# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise desktop integrations without changing a display, sending data or installing packages."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import subprocess as sp
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "bin"))
from xiuh import displays, phone, recording, updates


class Temporary(unittest.TestCase):
    def setUp(self):
        self.stack = stack = ExitStack()
        self.addCleanup(stack.close)
        self.root = Path(stack.enter_context(tempfile.TemporaryDirectory()))


def output(key, x=0):
    return dict(id=key, name=f"DP-{key}", width=1920, height=1080, scale=1,
                x=x, y=0, transform=0, refreshRate=60.0, mirrorOf="none",
                availableModes=["1920x1080@60.00Hz", "1280x720@60.00Hz"])


class Layouts(Temporary):
    def setUp(self):
        super().setUp()
        self.displays = [output(1), output(2, 1920)]
        for k, p in [("PROFILES", self.root / "profiles"), ("PENDING", self.root / "pending"),
                     ("RUNTIME", self.root)]:
            self.stack.enter_context(patch.object(displays, k, p))
        self.current = self.stack.enter_context(patch.object(displays, "_monitors", return_value=self.displays))
        self.runner = self.stack.enter_context(patch.object(displays, "apply"))
        self.stack.enter_context(patch.object(sp, "Popen"))
        self.request = ["try", "DP-2", "1280x720@60.00", "1.25", "left", "DP-1"]

    def test_sides_and_scale(self):
        for side, expected in {"left":(-1024,0), "top":(0,-576), "right":(1920,0),
                               "bottom":(0,1080), "mirror":(0,0)}.items():
            planned = displays.plan(self.displays, "DP-2", "1280x720@60.00", "1.25", side, "DP-1")
            row = planned["DP-2"]
            self.assertEqual((row["x"], row["y"]), expected)
            self.assertEqual(row["mirror"], "DP-1" if side == "mirror" else "")
            self.assertIn('position="%dx%d"' % expected, displays.command(planned))
        shrunk = displays.plan(self.displays, "DP-1", "1280x720@60.00", 1, "keep", "")
        self.assertEqual(shrunk["DP-2"]["x"], 1280)

    def test_unknown_modes_and_unsafe_data(self):
        for index, value in [(1,"unknown"),(2,"bad"),(3,"999"),(3,"nan"),(4,"disable"),(5,"DP-2")]:
            args = list(self.request)
            args[index] = value
            with self.assertRaises(ValueError):
                displays.handle(args)
        rows = displays.layout(self.displays)
        rows["DP-1"]["mode"] = '1920x1080@60"'
        with self.assertRaises(ValueError):
            displays.command(rows)
        self.runner.assert_not_called()

    def test_mirror_id_and_no_chains(self):
        self.displays[1]["mirrorOf"] = "1"
        self.assertEqual(displays.layout(self.displays)["DP-2"]["mirror"], "DP-1")
        with self.assertRaises(ValueError):
            displays.plan(self.displays, "DP-1", "1920x1080@60.00", 1, "mirror", "DP-2")

    def test_expire_and_stale_token(self):
        with patch.object(displays, "TIMEOUT", -.1):
            token = displays.handle(self.request)["token"]
        displays.handle(["cancel", "stale"])
        self.assertTrue(displays.PENDING.exists())
        displays.handle(["_watch", token])
        self.runner.assert_called_with(displays.layout(self.displays))
        self.assertFalse(displays.PENDING.exists() or displays.PROFILES.exists())

    def test_confirm_and_restore_same_hardware(self):
        original = list(self.displays)
        token = displays.handle(self.request)["token"]
        self.current.return_value = [original[0], dict(original[1], width=1280, height=720, scale=1.25, x=-1024)]
        self.assertTrue(displays.handle(["confirm", token])["saved"])
        self.assertFalse(displays.PENDING.exists())
        self.runner.reset_mock()
        self.current.return_value = original[:1]
        displays.handle(["restore"])
        self.runner.assert_not_called()
        self.current.return_value = original
        displays.handle(["restore"])
        self.runner.assert_called_once()
        self.assertEqual(self.runner.call_args.args[0]["DP-2"]["x"], -1024)

    def test_rollback_on_failure(self):
        self.runner.side_effect = [ValueError("mode rejected"), None]
        with self.assertRaises(ValueError):
            displays.handle(self.request)
        self.runner.assert_called_with(displays.layout(self.displays))
        self.assertFalse(displays.PENDING.exists())

    def test_no_changes_during_recording(self):
        with self.assertRaises(ValueError):
            displays.handle(self.request, recording=True)
        self.runner.assert_not_called()
        (self.root / "grabar.json").touch()
        displays.handle(self.request, recording=False)
        self.runner.assert_called_once()


class Phones(Temporary):
    def setUp(self):
        super().setUp()
        self.stack.enter_context(patch.object(phone, "LAB", False))
        self.stack.enter_context(patch.object(phone.shutil, "which", return_value="/test"))
        self.call = self.stack.enter_context(patch.object(phone, "_run"))
        self.call.side_effect = self.fake
        self.clip = "file:///nonexistent"
        self.connected = "abc_12"

    def fake(self, *args, **opts):
        if args[0]=="wl-paste":
            self.assertIn("text/uri-list", args)
            return self.clip
        if args[0]=="busctl":
            return json.dumps({"data":"Teléfono de prueba"})
        if "--list-available" in args:
            return self.connected
        return ""

    def test_confirmed_file(self):
        path = self.root / "foto con espacios %.png"
        path.write_bytes(b"OK")
        self.clip = path.as_uri()
        self.assertEqual(phone.handle(["status"])["devices"][0]["name"], "Teléfono de prueba")
        select = phone.handle(["copied"])
        self.assertEqual(select["file"], path.name)
        self.assertTrue(phone.handle(["file", "abc_12", select["token"]])["sent"])
        self.assertEqual(self.call.call_args.args, ("kdeconnect-cli", "--device", "abc_12", "--share", str(path)))
        path.write_bytes(b"Reemplazado")
        with self.assertRaises(ValueError):
            phone.handle(["file", "abc_12", select["token"]])

    def test_only_selected_local_file(self):
        for bad in ["https://example.org", "file://server/a", "file:///a\nfile:///b", "texto"]:
            self.clip = bad
            with self.assertRaises(ValueError):
                phone.handle(["copied"])
        self.connected = ""
        with self.assertRaises(ValueError):
            phone.handle(["clipboard", "abc_12"])
        for call in self.call.call_args_list:
            self.assertNotIn("--send-clipboard", call.args)
            self.assertNotIn("--share", call.args)

    def test_ring_clipboard_and_history(self):
        phone.handle(["ring", "abc_12"])
        self.assertEqual(self.call.call_args.args[-1], "--ring")
        phone.handle(["clipboard", "abc_12"])
        self.assertEqual(self.call.call_args.args[-1], "--send-clipboard")
        with patch.object(phone.history, "resolve", return_value=self.root / "DVG.png") as resolve:
            phone.handle(["capture","abc_12","opaque"])
            resolve.assert_called_once_with("opaque")
            self.assertEqual(self.call.call_args.args[-2:], ("--share", str(self.root / "DVG.png")))

    def test_browse(self):
        with patch.object(phone, "_device", side_effect=["",str(self.root)]) as device, patch.object(sp,"Popen") as start:
            self.assertTrue(phone.handle(["browse","abc_12"])["close"])
            self.assertEqual(device.call_args_list[0].args, ("abc_12","--mount"))
            self.assertEqual(start.call_args.args[0],["tanatl",str(self.root)])

    def test_unpaired_or_lab(self):
        for key in ["unknown", "-d", "tel\n", "abc_12 --device other"]:
            with self.assertRaises(ValueError):
                phone.handle(["ring",key])
        with patch.object(phone,"LAB",True):
            self.call.reset_mock()
            self.assertFalse(phone.handle(["status"])["devices"])
            with self.assertRaises(ValueError):
                phone.handle(["ring","abc_12"])
            self.call.assert_not_called()


class Versions(Temporary):
    def test_read_only_and_cached(self):
        backend = self.root / "backend.py"
        backend.touch()
        def row(name):
            return dict(name=name,installed="1",available="2",notes="Novedades")
        data = dict(ok=True,checkedAt="2026-12-26",updates=[row("pkg"),row("tanatl")],packages=[row("tanatl")])
        with (patch.object(updates,"BACKEND",backend), patch.object(updates,"CACHE",self.root),
              patch.dict(os.environ,{"XIUH_LAB":"0"}), patch.object(updates.shutil,"which",return_value="/test"),
              patch.object(sp,"run",return_value=sp.CompletedProcess([],0,stdout=json.dumps(data))) as probe):
            self.assertNotIn("updates",updates.handle(["cached"]))
            probe.assert_not_called()
            self.assertEqual(updates.handle(["check"])["updates"][0]["name"],"tanatl")
            self.assertIn("--updates",probe.call_args.args[0])
            updates.handle(["auto"])
            probe.assert_called_once()
            probe.side_effect = sp.TimeoutExpired("check",1)
            result=updates.handle(["check"])
            self.assertTrue(result["warning"])
            self.assertEqual(result["packages"][0]["notes"],"Novedades")
            with self.assertRaises(ValueError):
                updates.handle(["install"])


class Media(Temporary):
    def test_mix_does_not_change_system_audio(self):
        cmd=recording.audio_args(["audio.monitor","mic"], self.root / "a.flac")
        self.assertEqual(cmd.count("-i"),2)
        self.assertIn("amix=inputs=2", " ".join(cmd))
        self.assertNotIn("pactl",cmd)

    def test_preserve_original_if_no_output(self):
        segment = self.root / "0.mkv"
        segment.write_bytes(b"keep")
        target = self.root / "video.mp4"
        target.write_bytes(b"older")
        with patch.object(sp,"run",side_effect=sp.CalledProcessError(1, "ffmpeg")):
            with self.assertRaises(sp.CalledProcessError):
                recording.finalize(self.root,target,[(0,1)],True)
        self.assertEqual(segment.read_bytes(),b"keep")
        self.assertEqual(target.read_bytes(),b"older")


if __name__ == "__main__":
    unittest.main()
