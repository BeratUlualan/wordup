"""WordUp's windows on Linux. Takes the same arguments and prints the same answers as
macos/window.js. docs/ARCHITECTURE.md describes them."""
import os
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango  # noqa: E402

SHARED = os.path.join(os.environ["WORDUP_APP"], "shared")


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text.strip() + "\n")


STYLES = [line.split("\t") for line in read(os.path.join(SHARED, "styles.tsv")).split("\n") if line[0] != "#"]
LANGUAGES = read(os.path.join(SHARED, "languages.txt")).split("\n")
SAME = LANGUAGES[0]


class Window(Gtk.Window):
    """A window that ends with one word: the answer."""

    def __init__(self, title, width):
        super().__init__(title=title)
        self.answer = "Close"
        self.set_default_size(width, -1)
        self.set_resizable(False)
        self.set_keep_above(True)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_icon_name("accessories-text-editor")
        self.keys = Gtk.AccelGroup()
        self.add_accel_group(self.keys)
        self.box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, border_width=16)
        self.box.set_size_request(width, -1)
        self.add(self.box)
        self.connect("destroy", lambda *_: Gtk.main_quit())
        self.connect("key-press-event", self.escape)

    def escape(self, _, event):
        if event.keyval == Gdk.KEY_Escape:
            self.finish("Close")
            return True
        return False

    def finish(self, answer):
        self.answer = answer
        self.destroy()

    def button(self, label, action, key=None, tip="", icon=None, flat=False, default=False):
        b = Gtk.Button() if icon else Gtk.Button(label=label)
        if icon and icon.endswith(".svg"):      # a drawing of our own. "-symbolic" gives it the text color
            file = Gio.File.new_for_path(os.path.join(SHARED, "icons", icon))
            b.set_image(Gtk.Image.new_from_gicon(Gio.FileIcon.new(file), Gtk.IconSize.BUTTON))
            b.set_always_show_image(True)
        elif icon:
            b = Gtk.Button.new_from_icon_name(icon, Gtk.IconSize.BUTTON)
        b.connect("clicked", lambda *_: action())
        if flat:
            b.set_relief(Gtk.ReliefStyle.NONE)
        if default:
            b.get_style_context().add_class("suggested-action")
        if key:
            code, mods = Gtk.accelerator_parse(key)
            b.add_accelerator("clicked", self.keys, code, mods, 0)
            tip = "%s  (%s)" % (tip, Gtk.accelerator_get_label(code, mods)) if tip else ""
        if tip:
            b.set_tooltip_text(tip)
        return b

    def row(self, *left, right=(), stretch=None):
        row = Gtk.Box(spacing=8)
        for w in left:
            row.pack_start(w, w is stretch, w is stretch, 0)
        for w in reversed(right):
            row.pack_end(w, False, False, 0)
        self.box.pack_start(row, False, False, 0)

    def show_and_wait(self, focus=None):
        self.show_all()
        if focus:
            focus.grab_focus()
        self.present()
        Gtk.main()
        return self.answer


def small(text):
    label = Gtk.Label(label=text, xalign=0)
    label.get_style_context().add_class("dim-label")
    return label


def text_area(text, editable, max_height=360):
    view = Gtk.TextView(editable=editable, cursor_visible=editable, wrap_mode=Gtk.WrapMode.WORD_CHAR)
    view.get_buffer().set_text(text)
    scroll = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, max_content_height=max_height,
                                propagate_natural_height=True)
    if editable:
        for side in ("left_margin", "right_margin", "top_margin", "bottom_margin"):
            view.set_property(side.replace("_", "-"), 6)
        scroll.set_shadow_type(Gtk.ShadowType.IN)
        scroll.set_min_content_height(96)
    else:
        view.get_style_context().add_class("wordup-text")
    scroll.add(view)
    return scroll, view


def content(view):
    b = view.get_buffer()
    return b.get_text(b.get_start_iter(), b.get_end_iter(), False)


def busy(message):
    win = Window("WordUp", 300)
    win.set_accept_focus(False)       # the app you are in keeps the keyboard until the result shows
    spinner = Gtk.Spinner()
    spinner.start()
    win.row(spinner, small(message), right=[win.button("Cancel", lambda: win.finish("Close"))])
    win.show_all()
    Gtk.main()
    return "Close"


def header(win, name, answer):
    gear = win.button("", answer, "<Control>comma", "Settings", icon="emblem-system-symbolic", flat=True)
    win.row(small(name), right=[gear])


def error(name, text):
    win = Window("Couldn't rewrite", 520)
    header(win, name, lambda: win.finish("Settings"))
    win.box.pack_start(text_area(text, False)[0], True, True, 0)
    retry = win.button("Retry", lambda: win.finish("Retry"), "Return", default=True)
    win.row(right=[win.button("Sign in", lambda: win.finish("Connect")), retry])
    return win.show_and_wait(retry)


def result(name, at, versions):
    win = Window("WordUp", 520)
    state = {"at": at}

    def end(word):
        win.finish("%s %d" % (word, state["at"]))

    header(win, name, lambda: end("Settings"))
    original = small("")
    original.set_ellipsize(Pango.EllipsizeMode.END)
    original.set_max_width_chars(40)
    pencil = win.button("", lambda: end("Edit"), "<Control>e", "Edit the original text",
                        icon="pencil-symbolic.svg", flat=True)
    win.row(original, right=[pencil], stretch=original)
    scroll, view = text_area("", False)
    win.box.pack_start(scroll, True, True, 0)

    row = Gtk.Box(spacing=6)
    buttons = {}
    for i, (ident, label, tip) in enumerate(STYLES):
        b = win.button(label, lambda ident=ident: end(ident), "<Control>%d" % (i + 1), tip)
        row.pack_start(b, True, True, 0)
        buttons[ident] = b
    win.box.pack_start(row, False, False, 0)

    previous = win.button("", lambda: move(-1), "<Control>bracketleft", "Earlier version", icon="go-previous-symbolic")
    following = win.button("", lambda: move(1), "<Control>bracketright", "Later version", icon="go-next-symbolic")
    count = small("")
    retry = win.button("Retry", lambda: end("Retry"), "<Control>r", "Same style, different wording")
    copy = win.button("Copy", lambda: end("Copy"), "Return", "Copy and close", default=True)
    win.row(*([previous, count, following] if len(versions) > 1 else []), right=[retry, copy])

    def move(step):
        state["at"] = min(len(versions), max(1, state["at"] + step))
        draw()

    def draw():
        style, source, text = versions[state["at"] - 1]
        original.set_text("Original: " + " ".join(source.split())[:300])
        original.set_tooltip_text(source[:2000])
        view.get_buffer().set_text(text)
        for ident, b in buttons.items():
            context = b.get_style_context()
            (context.add_class if ident == style else context.remove_class)("suggested-action")
        count.set_text("%d of %d" % (state["at"], len(versions)))
        previous.set_sensitive(state["at"] > 1)
        following.set_sensitive(state["at"] < len(versions))

    draw()
    return win.show_and_wait(copy)


def edit(path, text):
    win = Window("Edit original text", 520)
    win.box.pack_start(small("Change your text, then rewrite it."), False, False, 0)
    scroll, view = text_area(text, True)
    win.box.pack_start(scroll, True, True, 0)

    def save():
        if content(view).strip():
            write(path, content(view))
            win.finish("Saved")

    win.row(right=[win.button("Cancel", lambda: win.finish("Close")),
                   win.button("Rewrite", save, "<Control>Return", "Rewrite", default=True)])
    return win.show_and_wait(view)


def fill(combo, items, value):
    combo.remove_all()
    for item in items:
        combo.append_text(item)
    combo.get_child().set_text(value)


def settings(folder, providers):
    def path(*parts):
        return os.path.join(folder, *parts)

    win = Window("WordUp settings", 480)
    ids = [p[0] for p in providers]
    models = {i: read(path("models", i + ".txt")) for i in ids}
    current = read(path("provider.txt"))
    state = {"id": current if current in ids else ids[0]}

    def add(title, widget, grow=False):
        win.box.pack_start(small(title), False, False, 0)
        win.box.pack_start(widget, grow, grow, 0)

    provider = Gtk.ComboBoxText()
    for ident, name, installed in providers:
        provider.append(ident, name + ("" if installed == "1" else " - not connected"))
    provider.set_active_id(state["id"])
    add("AI subscription", provider)
    model = Gtk.ComboBoxText.new_with_entry()
    add("Model (pick one, or type a name)", model)

    def show_models():
        known = [k for k in read(path("model-lists", state["id"] + ".txt")).split("\n") if k]
        fill(model, ["Default"] + known, models[state["id"]] or "Default")

    def keep_model():
        name = model.get_child().get_text().strip()
        models[state["id"]] = "" if name == "Default" else name

    def pick(_):
        keep_model()
        state["id"] = provider.get_active_id()
        show_models()

    show_models()
    provider.connect("changed", pick)

    custom = Gtk.Entry(text=read(path("custom.txt")))
    add('Your own command, used only with "Other". It gets the prompt on stdin and as "$1".', custom)
    first = Gtk.ComboBoxText()
    for ident, label, _ in STYLES:
        first.append(ident, label)
    first.set_active_id(read(path("first-style.txt")) or STYLES[0][0])
    add("First rewrite (the popup has buttons for the others)", first)
    language = Gtk.ComboBoxText.new_with_entry()
    fill(language, LANGUAGES, read(path("language.txt")) or SAME)
    add("Write in (pick a language, or type one). Grammar never translates.", language)
    scroll, style = text_area(read(path("style.txt")), True, 160)
    add("How to rewrite (not used by Grammar and AI prompt)", scroll, True)

    def save(answer):
        keep_model()
        for ident, name in models.items():
            write(path("models", ident + ".txt"), name)
        name = " ".join(language.get_child().get_text().split())
        write(path("language.txt"), "" if name == SAME else name)
        write(path("first-style.txt"), first.get_active_id() or STYLES[0][0])
        write(path("custom.txt"), custom.get_text())
        if content(style).strip():
            write(path("style.txt"), content(style))
        write(path("provider.txt"), state["id"])
        win.finish(answer)

    ok = win.button("Save", lambda: save("Saved"), default=True)
    win.row(win.button("Save and sign in", lambda: save("Connect")),
            right=[win.button("Cancel", lambda: win.finish("Close")), ok])
    return win.show_and_wait(ok)


def main(args):
    GLib.set_prgname("wordup")
    css = Gtk.CssProvider()
    css.load_from_data(b".wordup-text, .wordup-text text { background: transparent; font-size: 1.15em; }")
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, 600)
    kind = args[0]
    if kind == "busy":
        return busy(args[1])
    if kind == "error":
        return error(args[1], args[2])
    if kind == "edit":
        return edit(args[1], args[2])
    if kind == "settings":
        return settings(args[1], [a.split("|") for a in args[2:]])
    rest = args[3:]
    at = int(args[2])
    answer = result(args[1], at, [tuple(rest[i:i + 3]) for i in range(0, len(rest), 3)])
    return answer if " " in answer else "%s %d" % (answer, at)


print(main(sys.argv[1:]))
