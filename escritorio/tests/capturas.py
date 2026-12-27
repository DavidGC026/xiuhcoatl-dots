# SPDX-License-Identifier: GPL-3.0-or-later
"""Pruebas sin servidor gráfico, cámara, micrófono ni servicios reales."""
import importlib.machinery
import os
import socket
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import patch

source = Path(__file__).resolve().parents[1] / "bin/xiuhcoatl"
app = types.ModuleType("xiuhcoatl")
app.__file__ = str(source)
importlib.machinery.SourceFileLoader(app.__name__, str(source)).exec_module(app)


def monitor(**kw):
    return dict(dict(name="HDMI-A-1", x=-1080, y=-100, width=2400, height=1350,
                     scale=1.25, transform=1, activeWorkspace={"id": 5}), **kw)


def window(**kw):
    return dict(dict(stableId="a7", mapped=True, workspace={"id": 5}, at=[-1110, 20],
                     size=[1040, 700], title="privado", initialTitle="privado"), **kw)


class CaptureTests(unittest.TestCase):
    def test_compositor_crash_leaves_socket_files(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "RT", Path(temp) / "xiuhcoatl/test"):
            root = Path(temp) / "hypr/test"
            root.mkdir(parents=True)
            for name in (".socket.sock", ".socket2.sock"):
                with socket.socket(socket.AF_UNIX) as endpoint:
                    endpoint.bind(str(root / name))
            lock = root / "hyprland.lock"
            self.assertFalse(app.compositor_alive())
            lock.write_text(f"{os.getpid()}\nwayland-1\n")
            self.assertTrue(app.compositor_alive())
            lock.write_text("999999999\nwayland-1\n")
            self.assertFalse(app.compositor_alive())
            lock.unlink()
            self.assertFalse(app.compositor_alive())

    def test_displays(self):
        other = monitor(name="DP-2", x=0, focused=True, dpmsStatus=False)
        outputs = app.capture_outputs([monitor(), other, monitor(mirrorOf="HDMI-A-1")], [window()])
        self.assertEqual(len(outputs), 1)
        screen = outputs[0]
        self.assertEqual((screen["width"], screen["height"]), (1080, 1920))
        win = screen["windows"][0]
        self.assertEqual([win[k] for k in ("x", "y", "w", "h")], [0, 120, 1010, 700])
        self.assertEqual((win["left"], win["width"]), (-30, 1040))
        self.assertNotIn("privado", repr(outputs))
        self.assertEqual(app.focused([other, monitor()]), "HDMI-A-1")
        with self.assertRaises(app.CaptureProblem):
            app.capture_outputs([other], [])

    def test_choice_order_and_hidden_windows(self):
        clients = [
            window(hidden=True), window(mapped=False), window(visible=False), window(at=[10, 10]),
            window(stableId=None), window(workspace={"id": 1}),
            window(xwayland=True, initialTitle="quickshell", size=[100, 100]),
            window(), window(stableId="b", floating=True),
            window(stableId="c", workspace={"id": -5}),
            window(stableId="d", workspace={"id": 6}, focusHistoryID=2, pinned=True),
        ]
        wins = app.capture_outputs([monitor(specialWorkspace={"id": -5})], clients)[0]["windows"]
        self.assertEqual([w["id"] for w in wins], ["c", "b", "d", "a7"])

    def test_region_and_window_do_not_fall_back_to_the_screen(self):
        output = app.capture_outputs([monitor()], [window()])[0]
        dest = "/tmp/DVG test.mp4"

        def args(mode, rect=(), win="", audio=""):
            return app.recording_args(mode, output, rect, win, audio, dest)

        region = args("region", [10, 34, 80, 32])
        self.assertIn("-1070,-66 80x32", region)
        self.assertEqual(region[-1], dest)
        self.assertFalse(any("audio" in a for a in region))
        self.assertIn("--audio=virtual", args("screen", audio="virtual"))
        self.assertEqual(args("window", win="a7"), [str(app.ORBITA), "--grabar-ventana", "a7", dest, ""])
        for bad in ([0, 0, 1, 3], [-1, 0, 7, 8], [1077, 8, 6, 12], [110, 1919, 20, 2]):
            with self.assertRaises(app.CaptureProblem):
                args("region", bad)
        with self.assertRaises(app.CaptureProblem):
            args("window", win="closed")
        with self.assertRaises(app.CaptureProblem):
            args("unknown")

    def test_audio_requires_an_explicit_available_device(self):
        with patch.object(app, "out") as call:
            self.assertEqual(app.audio_input("off"), "")
            call.assert_not_called()
            sources = "1\tvirtual.monitor\tPipeWire\n2\tinput\tPipeWire"
            call.side_effect = ["virtual", sources, "input", sources, "virtual.monitor", sources, "no", sources]
            self.assertEqual(app.audio_input("system"), "virtual.monitor")
            self.assertEqual(app.audio_input("mic"), "input")
            with self.assertRaises(app.CaptureProblem):
                app.audio_input("mic")
            with self.assertRaises(app.CaptureProblem):
                app.audio_input("system")

    def test_stopping_twice_never_starts_a_new_recording(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "RT", Path(temp)), \
             patch.object(app, "recording_indicator"), patch.object(app, "spawn") as spawn:
            app.record("stop")
            app.record("stop")
            spawn.assert_not_called()

    def test_print_stops_recording_without_showing_the_selector(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "RT", Path(temp)), \
             patch.object(app, "active_recording", return_value={"pid": 1234}), \
             patch.object(app.os, "kill") as signal, patch.object(app, "screenshot") as selector:
            app.main(["screenshot"])
            signal.assert_called_once_with(1234, app.signal.SIGINT)
            selector.assert_not_called()
            # The application being recorded can close just as Print is pressed.
            signal.side_effect = ProcessLookupError()
            app.main(["screenshot"])
            selector.assert_not_called()

    def test_photo_shortcuts_still_work_while_recording(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "RT", Path(temp)), \
             patch.object(app, "active_recording", return_value={"pid": 1234}) as active, \
             patch.object(app.os, "kill") as signal, patch.object(app, "screenshot") as selector:
            for flags in (["--edit"], ["--full"], ["--full", "--edit"]):
                app.main(["screenshot", *flags])
                selector.assert_called_with(flags)
            active.return_value = None
            app.main(["screenshot"])
            selector.assert_called_with([])
            signal.assert_not_called()

    def test_invalid_image_never_reaches_the_clipboard(self):
        with patch.object(app, "copy_to_clipboard") as call, self.assertRaises(app.CaptureProblem):
            app.picture(b"")
        call.assert_not_called()

    def test_clipboard_does_not_wait_for_future_pastes(self):
        data = b"\x89PNG\r\n\x1a\nexample"
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "notify") as notify, \
             patch.object(app, "folder", return_value=Path(temp) / "photo"), \
             patch.object(app.sp, "run") as copy:
            app.picture(data)
            copy.assert_called_once_with(["wl-copy", "--type", "image/png"], input=data,
                                         stdout=app.sp.DEVNULL, stderr=app.sp.DEVNULL,
                                         check=True, timeout=7)
            notify.assert_called_once_with("Captura copiada", "photo.png")
            self.assertEqual((Path(temp) / "photo.png").read_bytes(), data)

    def test_clipboard_error_keeps_the_file_and_reports_it(self):
        data = b"\x89PNG\r\n\x1a\nexample"
        with tempfile.TemporaryDirectory() as temp, patch.object(app, "notify") as notify, \
             patch.object(app, "folder", return_value=Path(temp) / "photo"), \
             patch.object(app, "copy_to_clipboard", side_effect=app.sp.CalledProcessError(1, "wl-copy")):
            app.picture(data)
            self.assertEqual(notify.call_args.args[0], "Captura guardada")
            self.assertEqual((Path(temp) / "photo.png").read_bytes(), data)


if __name__ == "__main__":
    unittest.main()
