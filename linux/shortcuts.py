"""Adds or removes WordUp's two keyboard shortcuts.

    shortcuts.py add <path to wordup.sh>
    shortcuts.py remove

Knows GNOME (Ubuntu, Pardus GNOME), Cinnamon (Linux Mint) and Xfce (Xubuntu, Pardus Xfce).
On other desktops it prints the two commands to bind by hand.
"""
import os
import shutil
import subprocess
import sys

from gi.repository import Gio

SHORTCUTS = [("wordup-selection", "WordUp", "selection", "r"),
             ("wordup-clipboard", "WordUp copied text", "clipboard", "c")]


def has_schema(name):
    source = Gio.SettingsSchemaSource.get_default()
    return bool(source and source.lookup(name, True))


def custom_keys(schema, base, list_key, use_paths, binding_is_list, command):
    """GNOME and Cinnamon both keep a list of custom shortcuts, with small differences."""
    keys = Gio.Settings.new(schema)
    paths = [base + s[0] + "/" for s in SHORTCUTS]
    ours = paths if use_paths else [s[0] for s in SHORTCUTS]
    others = [k for k in keys.get_strv(list_key) if k not in ours]
    for path, (_, label, mode, key) in zip(paths, SHORTCUTS):
        item = Gio.Settings.new_with_path(schema + ".custom-keybinding", path)
        if not command:
            for name in ("name", "command", "binding"):
                item.reset(name)
            continue
        item.set_string("name", label)
        item.set_string("command", '"%s" %s' % (command, mode))
        accelerator = "<Control><Alt>" + key
        if binding_is_list:
            item.set_strv("binding", [accelerator])
        else:
            item.set_string("binding", accelerator)
    keys.set_strv(list_key, others + (ours if command else []))


def xfce(command):
    for _, _, mode, key in SHORTCUTS:
        args = ["xfconf-query", "-c", "xfce4-keyboard-shortcuts", "-p", "/commands/custom/<Primary><Alt>" + key]
        if command:
            args += ["-n", "-t", "string", "-s", '"%s" %s' % (command, mode)]
        else:
            args += ["-r"]
        subprocess.run(args, check=bool(command), stderr=None if command else subprocess.DEVNULL)


def main():
    command = sys.argv[2] if sys.argv[1] == "add" else None
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "").lower()
    gnome = "org.gnome.settings-daemon.plugins.media-keys"
    cinnamon = "org.cinnamon.desktop.keybindings"
    done = True
    if "xfce" in desktop and shutil.which("xfconf-query"):
        xfce(command)
    elif "cinnamon" in desktop and has_schema(cinnamon):
        custom_keys(cinnamon, "/org/cinnamon/desktop/keybindings/custom-keybindings/",
                    "custom-list", False, True, command)
    elif any(d in desktop for d in ("gnome", "unity", "budgie")) and has_schema(gnome):
        custom_keys(gnome, "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/",
                    "custom-keybindings", True, False, command)
    else:
        done = False
    Gio.Settings.sync()
    if command and not done:
        print("WordUp can't set shortcuts on this desktop. In its keyboard settings, add:")
        for _, _, mode, key in SHORTCUTS:
            print('  Ctrl+Alt+%s   "%s" %s' % (key.upper(), command, mode))


main()
