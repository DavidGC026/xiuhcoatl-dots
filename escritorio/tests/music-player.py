# SPDX-License-Identifier: GPL-3.0-or-later
"""Silent MPRIS test peer. Only for the isolated Hyprland integration tests."""

import os
import signal
import sys
import time
from pathlib import Path

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

if not (
    os.getenv("XIUH_LAB") == "1"
    and os.getenv("DBUS_SYSTEM_BUS_ADDRESS") == "unix:path=/nonexistent"
    and os.getenv("XDG_RUNTIME_DIR", "").startswith(("/tmp/xiuh.", "/tmp/xiuh21."))
    and os.getenv("DBUS_SESSION_BUS_ADDRESS")
    and (str(Path.home()).startswith("/tmp/xiuh.") or str(Path.home()).endswith("/qa/home-lab"))
):
    raise SystemExit("Se necesita un escritorio de prueba aislado.")
DBusGMainLoop(set_as_default=True)
ROOT = "org.mpris.MediaPlayer2"
PLAYER = ROOT + ".Player"
PROPS = "org.freedesktop.DBus.Properties"
SIDE = sys.argv[1] if len(sys.argv) > 1 else "dvg_prueba"
if not SIDE.isidentifier():
    raise SystemExit("Nombre de sesión incorrecto.")
COVER = Path(sys.argv[2]).resolve().as_uri() if len(sys.argv) > 2 else ""
EVENTS = Path(os.environ["XDG_RUNTIME_DIR"]) / (SIDE + ".events")
STATION = SIDE == "radio"
TRACKS = [
    "Fuego de obsidiana",
    "Luna sobre el valle",
    "El viaje de la serpiente de fuego por la noche de Tenochtitlán",
]


class Player(dbus.service.Object):
    def __init__(self):
        self.bus = dbus.SessionBus()
        self.owner = dbus.service.BusName(ROOT + "." + SIDE, self.bus)
        super().__init__(self.owner, "/org/mpris/MediaPlayer2")
        self.track = 0
        self.start = time.monotonic()
        self.pos = 67.0
        self.status = "Playing"
        self.volume = 0.68
        self.shuffle = False
        self.loop = "None"

    def event(self, text):
        with EVENTS.open("a") as f:
            print(text, file=f)

    def where(self):
        current = self.pos + (time.monotonic() - self.start if self.status == "Playing" else 0)
        return int(1e6 * (current if STATION else min(current, 224)))

    def data(self):
        info = {
            "mpris:trackid": dbus.ObjectPath("/dvg/track" + str(self.track)),
            "xesam:title": TRACKS[self.track],
            "xesam:album": "Crónicas del sol",
            "xesam:artist": dbus.Array(["Aurelia del Sur"], signature="s"),
        }
        if not STATION:
            info["mpris:length"] = dbus.Int64(224000000)
        if self.track != 1 and COVER:
            info["mpris:artUrl"] = COVER
        return dbus.Dictionary(info, signature="sv")

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        if interface == ROOT:
            return {
                "Identity": "Radio DVG" if STATION else "Subsonic Player",
                "DesktopEntry": SIDE,
                "CanRaise": True,
                "CanQuit": False,
                "HasTrackList": False,
                "SupportedUriSchemes": dbus.Array(["file"], signature="s"),
                "SupportedMimeTypes": dbus.Array(["audio/ogg"], signature="s"),
            }
        if interface == PLAYER:
            return {
                "PlaybackStatus": self.status,
                "Metadata": self.data(),
                "Rate": 1.0,
                "Position": dbus.Int64(self.where()),
                "CanControl": True,
                "Volume": self.volume,
                "Shuffle": self.shuffle,
                "LoopStatus": self.loop,
                "MaximumRate": 1.0,
                "MinimumRate": 1.0,
                "CanGoNext": not STATION,
                "CanGoPrevious": not STATION,
                "CanSeek": not STATION,
                "CanPause": True,
                "CanPlay": True,
            }
        return {}

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, interface, prop):
        return self.GetAll(interface)[prop]

    @dbus.service.method(PROPS, in_signature="ssv", out_signature="")
    def Set(self, interface, prop, value):
        if interface == PLAYER and prop in ["Volume", "Shuffle", "LoopStatus"]:
            setattr(self, {"Volume": "volume", "Shuffle": "shuffle", "LoopStatus": "loop"}[prop], value)
            self.event(str(prop) + " " + str(value))
            self.PropertiesChanged(PLAYER, {prop: value}, [])

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, iface, changed, invalid):
        pass

    @dbus.service.signal(PLAYER, signature="x")
    def Seeked(self, position):
        pass

    def update(self, state):
        self.pos = self.where() / 1e6
        self.start = time.monotonic()
        self.status = state
        self.event(state)
        self.PropertiesChanged(PLAYER, {"PlaybackStatus": state}, [])

    @dbus.service.method(ROOT)
    def Raise(self):
        self.event("Raise")

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.update("Paused" if self.status == "Playing" else "Playing")

    @dbus.service.method(PLAYER)
    def Play(self):
        self.update("Playing")

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.update("Paused")

    @dbus.service.method(PLAYER)
    def Stop(self):
        self.update("Stopped")

    def skip(self, direction):
        self.track = (self.track + direction) % len(TRACKS)
        self.event("Track " + str(self.track))
        self.pos = 0
        self.start = time.monotonic()
        self.PropertiesChanged(PLAYER, {"Metadata": self.data()}, [])
        self.Seeked(dbus.Int64(0))

    @dbus.service.method(PLAYER)
    def Next(self):
        self.skip(1)

    @dbus.service.method(PLAYER)
    def Previous(self):
        self.skip(-1)

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, position):
        if track == self.data()["mpris:trackid"] and not STATION:
            self.start = time.monotonic()
            self.pos = position / 1e6
            self.event("Seek " + str(position))
            self.Seeked(dbus.Int64(position))

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        self.SetPosition(self.data()["mpris:trackid"], self.where() + offset)


service = Player()
loop = GLib.MainLoop()
signal.signal(signal.SIGTERM, lambda *_: loop.quit())
print("Listo", flush=True)
loop.run()
