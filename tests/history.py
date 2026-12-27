"""Pruebas aisladas del historial. Sin red, privilegios ni aplicaciones reales."""

import json
import os
import subprocess as sp
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "bin"))
from xiuh import history  # noqa: E402

MP4 = b"\0\0\0\x18ftypisom" + b"\0" * 20
PHOTO = "DVG-20260102-030405-7.png"
VIDEO = "DVG-20260103-030405-123456.mp4"


class HistoryTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="xiuh historial ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.photos = self.root / "PICTURES" / "Capturas de pantalla"
        self.videos = self.root / "VIDEOS" / "Grabaciones"
        self.photos.mkdir(parents=True)
        self.videos.mkdir(parents=True)
        self.photo, self.video = self.photos / PHOTO, self.videos / VIDEO
        self.photo.write_bytes(history.PNG + b"foto")
        self.video.write_bytes(MP4)
        self.calls, self.frames, self.trim_fails = [], [], False
        env = {
            "XIUH_LAB": "1", "HYPRLAND_INSTANCE_SIGNATURE": "prueba",
            "XDG_RUNTIME_DIR": str(self.root / "run"), "XDG_CACHE_HOME": str(self.root / "cache"),
            "XDG_DATA_HOME": str(self.root / "data"), "XDG_DATA_DIRS": str(self.root / "sistema"),
        }
        self.launch = mock.Mock()
        for patch in (
            mock.patch.dict(os.environ, env),
            mock.patch.object(history, "run", self.fake_run),
            mock.patch.object(history, "launch", self.launch),
        ):
            patch.start()
            self.addCleanup(patch.stop)

    def fake_run(self, args, error, **opts):
        self.calls.append((args, opts))
        if args[0] == "xdg-user-dir":
            return os.fsencode(self.root / args[1]) + b"\n"
        if args[0] == "ffprobe":
            return b"12.5\n"
        if args[0] == "ffmpeg":
            if args[-1] == "pipe:1":
                return self.frames.pop(0) if self.frames else history.PNG + b"mini"
            if self.trim_fails:
                raise ValueError(error)
            Path(args[-1]).write_bytes(MP4 + b"recorte")
        if args[:2] == ["gio", "trash"]:
            Path(args[2]).rename(self.root / "papelera")
        return b""

    def used(self, tool):
        return [(args, opts) for args, opts in self.calls if args[0] == tool]

    def token(self, path):
        return next(item.token for item in history.captures() if item.path == path)

    def live(self):
        return mock.patch.dict(os.environ, {"XIUH_LAB": "0"})

    def test_list_only_valid_captures_without_paths(self):
        for name in ("otra.png", "DVG-20261399-030405-1.png", "DVG-20260102-030405-1234567.png",
                     "DVG-20260102-030405-1.mp4", "DVG-20260102-030405-2.png\n"):
            (self.photos / name).write_bytes(history.PNG + b"x")
        (self.photos / "DVG-20260102-030405-3.png").touch()
        (self.photos / "DVG-20260102-030405-4.png").write_bytes(b"no es imagen")
        (self.photos / "DVG-20260102-030405-5.png").symlink_to(self.photo)
        result = history.handle(["list"])
        self.assertEqual([item["kind"] for item in result["items"]], ["video", "photo"])
        self.assertFalse(result["more"])
        text = json.dumps(result)
        self.assertNotIn(str(self.root), text)
        self.assertNotIn("DVG-", text)

    def test_filter_and_limit(self):
        (self.photos / "DVG-20260104-030405-1.png").write_bytes(history.PNG + b"b")
        result = history.handle(["list", "photo", "1"])
        self.assertEqual([item["kind"] for item in result["items"]], ["photo"])
        self.assertTrue(result["more"])
        self.assertEqual(len(history.handle(["list", "video", "9"])["items"]), 1)

    def test_missing_folders_are_empty(self):
        self.photo.unlink()
        self.photos.rmdir()
        self.video.unlink()
        self.assertEqual(history.handle(["list"])["items"], [])

    def test_token_is_validated_and_expires(self):
        token = self.token(self.photo)
        self.assertEqual(history.resolve(token), self.photo)
        for bad in ("", "../" + PHOTO, str(self.photo), token.upper() + "\n", "0" * 32, None):
            with self.assertRaises(ValueError):
                history.resolve(bad)
        self.photo.write_bytes(history.PNG + b"contenido distinto")
        with self.assertRaises(ValueError):
            history.resolve(token)

    def test_symlinked_folder_is_ignored(self):
        moved = self.root / "externa"
        self.photos.rename(moved)
        self.photos.symlink_to(moved)
        self.assertEqual([item.kind for item in history.captures()], ["video"])

    def test_active_recording_is_hidden_but_stale_state_is_not(self):
        state = self.root / "run/xiuhcoatl/prueba"
        state.mkdir(parents=True)
        (state / "grabar.json").write_text(json.dumps(dict(pid=os.getpid(), dest=str(self.video))))
        self.assertEqual(len(history.captures()), 2)
        with mock.patch.object(history, "active_recording", return_value=VIDEO):
            self.assertEqual([item.kind for item in history.captures()], ["photo"])

    def test_thumbnail_is_private_and_cached(self):
        token = self.token(self.video)
        self.frames = [b"", history.PNG + b"primer cuadro"]
        first = history.handle(["thumb", token])
        self.assertEqual(first["duration"], 12.5)
        self.assertIn("%20", first["image"])
        self.assertEqual(len(self.used("ffmpeg")), 2)
        self.assertEqual(history.handle(["thumb", token]), first)
        self.assertEqual(len(self.used("ffmpeg")), 2)
        cache = self.root / "cache/xiuhcoatl/historial"
        self.assertEqual(cache.stat().st_mode & 0o777, 0o700)
        self.assertEqual([file.stat().st_mode & 0o777 for file in cache.iterdir()], [0o600])

    def test_lab_blocks_desktop_actions(self):
        token = self.token(self.photo)
        for action in history.ACTIONS:
            with self.assertRaises(ValueError):
                history.handle([action, token])
        self.assertTrue(self.photo.exists())
        self.assertFalse(self.used("gio") or self.used("wl-copy"))
        self.launch.assert_not_called()

    def test_copy_uses_the_right_type(self):
        with self.live():
            history.handle(["copy", self.token(self.photo)])
            history.handle(["copy", self.token(self.video)])
        photo, video = self.used("wl-copy")
        self.assertEqual(photo[0][-1], "image/png")
        self.assertEqual(video[0][-1], "text/uri-list")
        self.assertEqual(video[1]["input"], (self.video.as_uri() + "\r\n").encode())

    def test_trash_moves_and_reports_failure(self):
        with self.live():
            history.handle(["trash", self.token(self.photo)])
            self.assertTrue((self.root / "papelera").exists())
            token = self.token(self.video)
            with mock.patch.object(Path, "rename"), self.assertRaises(ValueError):
                history.handle(["trash", token])
        self.assertTrue(self.video.exists())

    def test_edit_and_folder_commands(self):
        with self.live():
            history.handle(["edit", self.token(self.photo)])
            args = self.launch.call_args.args[0]
            target = Path(args[-1])
            self.assertEqual(target.parent, self.photos)
            self.assertNotEqual(target, self.photo)
            self.assertTrue(history.NAME.fullmatch(target.name))
            with self.assertRaises(ValueError):
                history.handle(["edit", self.token(self.video)])
            history.handle(["folder", self.token(self.photo)])
            self.assertEqual(self.launch.call_args.args[0], ["gio", "open", str(self.photos)])
            app = self.root / "data/applications/com.dvguzman.tanatl.desktop"
            app.parent.mkdir(parents=True)
            app.touch()
            history.handle(["folder", self.token(self.photo)])
            self.assertEqual(self.launch.call_args.args[0], ["gio", "launch", str(app), str(self.photos)])

    def test_long_clip_within_duration(self):
        token = self.token(self.video)
        with mock.patch.object(history, "duration", return_value=3600):
            self.assertEqual(history.handle(["trim", token, "1", "1800"]), {"done": True})
        self.assertEqual(self.video.read_bytes(), MP4)

    def test_trim_keeps_original(self):
        token = self.token(self.video)
        for times in (("5", "2"), ("0", "13"), ("0", "0.2"), ("-1", "3"), ("nan", "3"), ("1e1", "12")):
            with self.assertRaises(ValueError):
                history.handle(["trim", token, *times])
        self.trim_fails = True
        with self.assertRaises(ValueError):
            history.handle(["trim", token, "1", "3.5"])
        self.assertEqual(list(self.videos.iterdir()), [self.video])
        self.trim_fails = False
        self.assertEqual(history.handle(["trim", token, "1", "3.5"]), {"done": True})
        self.assertEqual(self.video.read_bytes(), MP4)
        self.assertEqual(len(list(self.videos.iterdir())), 2)
        self.assertEqual(sum(item.kind == "video" for item in history.captures()), 2)


class ProcessTest(unittest.TestCase):
    def test_errors_do_not_expose_details(self):
        secret = "/privado/archivo"
        for failure in (FileNotFoundError(secret), PermissionError(secret), sp.TimeoutExpired(secret, 1),
                        sp.CalledProcessError(1, secret)):
            with mock.patch.object(history.sp, "run", side_effect=failure):
                with self.assertRaises(ValueError) as caught:
                    history.run(["herramienta", secret], "Mensaje breve")
            self.assertNotIn(secret, str(caught.exception))

    def test_unknown_actions(self):
        for args in ([], ["rm"], ["list", "all", "-1"], ["list", "otro", "5"], ["trim", "x"]):
            with self.assertRaises(ValueError):
                history.handle(args)


if __name__ == "__main__":
    unittest.main()
