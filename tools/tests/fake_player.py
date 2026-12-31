# A make-believe music player for testing on Linux: it tells everybody a song title over MPRIS, and has a second song.
# Needs python3-dbus and python3-gi
import dbus, dbus.service, time
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True); bus = dbus.SessionBus(); name = dbus.service.BusName("org.mpris.MediaPlayer2.pretend", bus); P = "org.mpris.MediaPlayer2.Player"; born = time.time()
class Player(dbus.service.Object):
    songs = [("雨の歌", "Nobody"), ("Second Song", "Somebody")]; at = 0
    def facts(s):
        t, a = s.songs[s.at]; meta = dbus.Dictionary({"mpris:trackid": dbus.ObjectPath("/song/%d" % s.at), "xesam:title": t, "xesam:artist": dbus.Array([a], signature="s"), "mpris:length": dbus.Int64(200_000_000)}, signature="sv")
        return dbus.Dictionary({"PlaybackStatus": "Playing", "Metadata": meta, "Position": dbus.Int64(int((30 + time.time() - born) * 1e6)), "Rate": 1.0, "CanGoNext": True, "CanPause": True, "CanControl": True, "CanSeek": True}, signature="sv")
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(s, i, p): return s.facts()[p] if i == P else {"Identity": "Pretend"}[p]
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(s, i): return s.facts() if i == P else dbus.Dictionary({"Identity": "Pretend"}, signature="sv")
    @dbus.service.signal("org.freedesktop.DBus.Properties", signature="sa{sv}as")
    def PropertiesChanged(s, i, changed, gone): pass
    @dbus.service.method(P)
    def Next(s): s.at = 1; s.PropertiesChanged(P, {"Metadata": s.facts()["Metadata"]}, [])
    @dbus.service.method(P)
    def PlayPause(s): pass
Player(bus, "/org/mpris/MediaPlayer2"); print("ready", flush=True); GLib.MainLoop().run()
