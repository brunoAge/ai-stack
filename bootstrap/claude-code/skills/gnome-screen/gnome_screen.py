"""GNOME only: takes screenshots, moves the mouse and presses keys, so an agent can show or open what is on the screen.

Usage: /usr/bin/python3 -I gnome_screen.py <step> [<step> ...]
Steps, run in the order given:
  capture            the whole screen, no click needed (GNOME asks for a permission once: SKILL.md); prints the file's path
  pick               GNOME's own selector: the person picks an area or a window; prints the file's path
  wait S             seconds
  move X Y           pointer to the pixel (X, Y) of a whole-screen capture
  click left|right
  key esc|enter|tab|space|up|down|left|right
Every step is checked before the first one runs. With the screen locked it refuses, or stops midway.
Example, the menu of a top bar icon: move 1618 16 click right wait 1 capture key esc
"""
import datetime
import glob
import math
import os
import shutil
import sys
import tempfile
import time
import urllib.parse
import uuid

FOLDER = os.path.expanduser("~/.cache/gnome-screen")
KEEP = 100  # newest screenshots kept, so an agent that takes many does not fill the disk
MIN_FREE = 5 * 1024**3
STEPS = {"capture": 0, "pick": 0, "wait": 1, "move": 2, "click": 1, "key": 1}
BUTTONS = {"left": 272, "right": 273}  # BTN_LEFT, BTN_RIGHT of linux/input-event-codes.h
KEYS = {"esc": 1, "tab": 15, "enter": 28, "space": 57, "up": 103, "left": 105, "right": 106, "down": 108}
REFUSED = {1: "cancelled by the person", 2: "refused by the portal: no screenshot permission (SKILL.md, Permission)"}
RD, SC, DC = "org.gnome.Mutter.RemoteDesktop", "org.gnome.Mutter.ScreenCast", "org.gnome.Mutter.DisplayConfig"


def parse(args):
    steps, i = [], 0
    while i < len(args):
        name = args[i]
        if name not in STEPS:
            raise ValueError(f"unknown step: {name}")
        values = args[i + 1:i + 1 + STEPS[name]]
        if len(values) < STEPS[name]:
            raise ValueError(f"{name}: missing argument")
        if name in ("move", "wait"):
            values = [float(v) for v in values]
            if not all(math.isfinite(v) and v >= 0 for v in values):
                raise ValueError(f"{name}: use a finite number, zero or more")
        for step, names in (("click", BUTTONS), ("key", KEYS)):
            if name == step and values[0] not in names:
                raise ValueError(f"{name}: use {', '.join(names)}")
        steps.append((name, *values))
        i += 1 + STEPS[name]
    if not steps:
        raise ValueError(__doc__)
    return steps


def target(monitors, x, y):
    """The monitor that holds the pixel (x, y) of the capture, and the point relative to it."""
    for name, mx, my, width, height in monitors:
        if mx <= x < mx + width and my <= y < my + height:
            return name, x - mx, y - my
    raise ValueError(f"the point ({x:g}, {y:g}) is outside the monitors")


def check_space(folder, minimum=MIN_FREE):
    free = shutil.disk_usage(folder).free
    if free < minimum:
        raise RuntimeError(f"only {free / 1024**3:.1f} GB free on the disk of {folder}: free some space first")


def prune(folder, keep=KEEP):
    """Deletes the oldest shot-*.png of the folder beyond the `keep` newest; touches nothing else."""
    for old in sorted(glob.glob(os.path.join(folder, "shot-*.png")), key=os.path.getmtime)[:-keep]:
        os.remove(old)


def run(steps, Gio, GLib):
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)

    def call(dest, path, iface, method, fmt=None, *args):
        return bus.call_sync(dest, path, iface, method, GLib.Variant(fmt, args) if fmt else None,
                             None, Gio.DBusCallFlags.NONE, 5000, None).unpack()

    def check_unlocked():
        if call("org.gnome.ScreenSaver", "/org/gnome/ScreenSaver", "org.gnome.ScreenSaver", "GetActive")[0]:
            raise RuntimeError("the screen is locked")

    def shoot(interactive):
        """Asks the portal for a screenshot and moves the file to FOLDER."""
        os.makedirs(FOLDER, mode=0o700, exist_ok=True)
        check_space(FOLDER)
        token = "g" + uuid.uuid4().hex
        request = f"/org/freedesktop/portal/desktop/request/{bus.get_unique_name()[1:].replace('.', '_')}/{token}"
        loop, answer = GLib.MainLoop(), []

        def on_response(_bus, _sender, _path, _iface, _signal, params):
            answer.extend(params.unpack())
            loop.quit()

        bus.signal_subscribe("org.freedesktop.portal.Desktop", "org.freedesktop.portal.Request", "Response",
                             request, None, Gio.DBusSignalFlags.NO_MATCH_RULE, on_response)
        call("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.Screenshot",
             "Screenshot", "(sa{sv})", "", {"handle_token": GLib.Variant("s", token), "interactive": GLib.Variant("b", interactive)})
        GLib.timeout_add_seconds(60, loop.quit)
        loop.run()
        if not answer:
            raise RuntimeError("no answer from the portal in 60 s")
        if answer[0] != 0:
            raise RuntimeError(REFUSED.get(answer[0], f"the portal answered {answer[0]}"))
        out = os.path.join(FOLDER, datetime.datetime.now().strftime("shot-%Y%m%d-%H%M%S-%f.png"))
        shutil.move(urllib.parse.unquote(urllib.parse.urlparse(answer[1]["uri"]).path), out)
        prune(FOLDER)
        return out

    if not call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "(s)", "org.gnome.Shell")[0]:
        raise RuntimeError("no GNOME session here, and this script is for GNOME only")
    check_unlocked()
    session = lambda method, fmt=None, *args: call(RD, rd, RD + ".Session", method, fmt, *args)
    rd, streams, monitors = None, {}, []
    try:
        if any(s[0] in ("move", "click", "key") for s in steps):
            _, physical, logical, _ = call(DC, "/org/gnome/Mutter/DisplayConfig", DC, "GetCurrentState")
            size = {p[0][0]: (m[1], m[2]) for p in physical for m in p[1] if m[6].get("is-current")}
            for x, y, scale, turn, _primary, members, _ in logical:
                name = members[0][0]
                # shortcut: only 100% scale and no rotation; for HiDPI, turn the capture's pixel into a logical coordinate
                if scale != 1 or turn != 0:
                    raise RuntimeError(f"monitor {name} is scaled ({scale:g}) or rotated: only 100% and not rotated works")
                monitors.append((name, x, y, *size[name]))
            for s in steps:
                if s[0] == "move":
                    target(monitors, s[1], s[2])
            rd = call(RD, "/org/gnome/Mutter/RemoteDesktop", RD, "CreateSession")[0]
            sid = call(RD, rd, "org.freedesktop.DBus.Properties", "Get", "(ss)", RD + ".Session", "SessionId")[0]
            sc = call(SC, "/org/gnome/Mutter/ScreenCast", SC, "CreateSession", "(a{sv})",
                      {"remote-desktop-session-id": GLib.Variant("s", sid)})[0]
            streams = {m[0]: call(SC, sc, SC + ".Session", "RecordMonitor", "(sa{sv})", m[0], {})[0] for m in monitors}
            session("Start")
            time.sleep(1.0)  # GNOME adds the session's indicator to the top bar, and the icons next to it move left
        for name, *values in steps:
            if name != "wait":
                check_unlocked()  # the screen can lock midway
            if name == "move":
                monitor, x, y = target(monitors, *values)
                session("NotifyPointerMotionAbsolute", "(sdd)", streams[monitor], x, y)
            elif name == "click":
                for down in (True, False):
                    session("NotifyPointerButton", "(ib)", BUTTONS[values[0]], down)
            elif name == "key":
                for down in (True, False):
                    session("NotifyKeyboardKeycode", "(ub)", KEYS[values[0]], down)
            elif name == "wait":
                time.sleep(values[0])
            else:
                print("ok", shoot(name == "pick"), flush=True)
            time.sleep(0.1)
    finally:
        if rd:
            try:
                session("Stop")
            except GLib.Error:
                pass  # already closed


def selftest():
    assert parse("move 10 20 click right wait 1.5 capture key esc pick".split()) == [
        ("move", 10.0, 20.0), ("click", "right"), ("wait", 1.5), ("capture",), ("key", "esc"), ("pick",)]
    for bad in ("", "jump", "move 10", "move a 1", "move nan 1", "wait -1", "wait inf", "click middle", "key f1"):
        try:
            parse(bad.split())
        except ValueError:
            continue
        raise AssertionError(f"accepted: {bad!r}")
    monitors = [("first", 0, 0, 1920, 1200), ("second", 1920, 0, 2560, 1440)]
    assert target(monitors, 1618, 16) == ("first", 1618, 16)
    assert target(monitors, 2000, 100) == ("second", 80, 100)
    try:
        target(monitors, 100, 1300)
        raise AssertionError("accepted a point outside")
    except ValueError:
        pass
    with tempfile.TemporaryDirectory() as d:
        for i in range(7):
            p = os.path.join(d, f"shot-{i}.png")
            open(p, "w").close()
            os.utime(p, (i, i))
        open(os.path.join(d, "other.png"), "w").close()
        prune(d, keep=3)
        assert sorted(os.listdir(d)) == ["other.png", "shot-4.png", "shot-5.png", "shot-6.png"]
        check_space(d, minimum=0)
        try:
            check_space(d, minimum=1 << 62)
            raise AssertionError("accepted a full disk")
        except RuntimeError:
            pass
    print("gnome_screen: selftest OK")


def main(argv):
    if argv[1:] == ["--selftest"]:
        selftest()
        return 0
    try:
        steps = parse(argv[1:])
    except ValueError as e:
        print(e, file=sys.stderr)
        return 2
    try:
        import gi
        gi.require_version("Gio", "2.0")
        from gi.repository import Gio, GLib
    except (ImportError, ValueError):
        print("failed: this Python has no PyGObject; run it with /usr/bin/python3 (Ubuntu package python3-gi)", file=sys.stderr)
        return 1
    try:
        run(steps, Gio, GLib)
    except Exception as e:  # GLib.Error, OSError, no space, a refusal of the portal
        print(f"failed: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
