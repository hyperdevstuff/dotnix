import json
import subprocess
import sys

import gi

gi.require_version("GioUnix", "2.0")
from gi.repository import Gio, GioUnix, GLib


def window_recency(window):
    timestamp = window.get("focus_timestamp") or {}
    return (timestamp.get("secs", 0), timestamp.get("nanos", 0))


def desktop_aliases(app):
    return {
        value.casefold()
        for value in (
            app.get_id().removesuffix(".desktop"),
            app.get_startup_wm_class(),
        )
        if value
    }


def main():
    mango = sys.argv[1:] == ["--mango"]
    try:
        if mango:
            response = json.loads(subprocess.check_output(["mmsg", "get", "all-clients"]))
            windows = [dict(client, app_id=client.get("appid")) for client in response["clients"]]
            windows.sort(key=lambda client: not client.get("is_focused"))
        else:
            windows = json.loads(subprocess.check_output(["niri", "msg", "--json", "windows"]))
            windows.sort(key=window_recency, reverse=True)
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError) as error:
        print(f"Could not list compositor windows: {error}", file=sys.stderr)
        windows = []

    apps = sorted(
        (app for app in Gio.AppInfo.get_all() if isinstance(app, GioUnix.DesktopAppInfo) and app.should_show()),
        key=lambda app: app.get_display_name().casefold(),
    )
    open_ids = {(window.get("app_id") or "").casefold() for window in windows}
    names_by_id = {alias: app.get_display_name() for app in apps for alias in desktop_aliases(app)}
    entries = []
    for window in windows:
        app_id = window.get("app_id") or ""
        app_name = names_by_id.get(app_id.casefold(), app_id)
        title = window.get("title") or ""
        label = " — ".join(value for value in (app_name, title) if value)
        entries.append((label or "Untitled window", window["id"]))
    for app in apps:
        if desktop_aliases(app).isdisjoint(open_ids):
            entries.append((f"{app.get_display_name()} — Launch", app))

    if not entries:
        return 0
    result = subprocess.run(
        ["fuzzel", "--dmenu", "--index", "--only-match", "--prompt", "Window or app: "],
        input="".join(" ".join(label.split()) + "\n" for label, _ in entries),
        text=True,
        stdout=subprocess.PIPE,
    )
    if result.returncode != 0 or not result.stdout.strip().isdigit():
        return 0
    index = int(result.stdout)
    if index >= len(entries):
        return 1
    _, target = entries[index]
    if isinstance(target, int):
        if mango:
            return subprocess.call(["mmsg", "dispatch", "focusid", f"client,{target}"])
        return subprocess.call(["niri", "msg", "action", "focus-window", "--id", str(target)])
    try:
        return 0 if target.launch([], None) else 1
    except GLib.Error as error:
        print(f"Could not launch {target.get_display_name()}: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
