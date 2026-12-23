"""WordUp's windows on Linux. Takes the same arguments and prints the same answers as
macos/window.js. docs/ARCHITECTURE.md describes them."""
import os
import re
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango  # noqa: E402

from changes import PUNCTUATION, UNIT, changes  # noqa: E402

SHARED = os.path.join(os.environ["WORDUP_APP"], "shared")


def read(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def write_exactly(path, text):
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(text)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text.strip() + "\n")


STYLES = [line.split("\t") for line in read(os.path.join(SHARED, "styles.tsv")).split("\n") if line[0] != "#"]
LANGUAGES = read(os.path.join(SHARED, "languages.txt")).split("\n")
SAME = LANGUAGES[0]
# Your own styles are next to the other settings.
OWN = os.environ.get("WORDUP_DIR", "")
MINE = [line.split("\t") for line in read(os.path.join(OWN, "styles.tsv")).split("\n") if line] if OWN else []
MOST_STYLES = 8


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


def count_words(text):
    return sum(1 for word, _ in UNIT.findall(text) if not re.fullmatch("[%s]+" % PUNCTUATION, word))


def result(name, at, versions):
    def path(*parts):
        return os.path.join(OWN, *parts)

    # The size that the person gave the window, else one that fits the text.
    size = [int(n) for n in read(path("size.txt")).split() if n.isdigit()]
    sized = len(size) == 2 and size[0] >= 520
    win = Window("WordUp", size[0] if sized else 600)
    win.set_resizable(True)
    win.box.set_size_request(520, -1)
    win.box.set_spacing(8)
    versions = [list(v) for v in versions]
    state = {"at": at, "marked": False, "pieces": None, "drawing": False, "asked": None,
             "open": read(path("original.txt")) == "open"}

    def current():
        return versions[state["at"] - 1]

    def end(word):
        keep()
        for i, version in enumerate(versions):
            if len(version) > 3:                 # the person changed it
                write_exactly(os.path.join(os.environ["WORDUP_TMP"], "text-%d" % (i + 1)), version[2])
        win.finish("%s %d" % (word, state["at"]))

    # The AI and the language. Another choice is kept for next time, and rewrites the text right away.
    connected = [line.split("|") for line in read(path("connected.txt")).split("\n") if line.endswith("|1")]
    connected = [p for p in connected if p[0] != "custom" or read(path("custom.txt"))]
    ai = read(path("provider.txt"))
    menu = Gtk.ComboBoxText()
    if ai in [p[0] for p in connected]:
        for ident, label, _ in connected:
            menu.append(ident, label)
    else:
        menu.append(ai, name)
    menu.set_active_id(ai)
    menu.set_tooltip_text("The AI. Another one rewrites your text again")
    tongue = read(path("language.txt")) or SAME
    language = Gtk.ComboBoxText()
    for item in LANGUAGES + ([] if tongue in LANGUAGES else [tongue]):
        language.append(item, item)
    language.set_active_id(tongue)
    language.set_tooltip_text("Write in this language")

    def pick_ai(_):
        write(path("provider.txt"), menu.get_active_id())
        end("Retry")

    def pick_language(_):
        picked = language.get_active_id()
        write(path("language.txt"), "" if picked == SAME else picked)
        # Grammar never translates.
        end(STYLES[0][0] if current()[0] == "grammar" and picked != SAME else "Retry")

    menu.connect("changed", pick_ai)
    language.connect("changed", pick_language)
    for combo in (menu, language):
        combo.get_style_context().add_class("wordup-menu")
    gear = win.button("", lambda: end("Settings"), "<Control>comma", "Settings", icon="emblem-system-symbolic", flat=True)
    win.row(menu, right=[language, gear])
    win.box.pack_start(Gtk.Separator(), False, False, 0)

    # Styles. Your own follow the others and continue on the next line.
    every = STYLES + [(ident, label, "Your own style: " + label) for ident, label in MINE]
    win.row(small("Writing style"), right=[small("Ctrl 1\u2013%d" % min(9, len(every)))])
    pills = Gtk.Box(spacing=6)
    buttons, wide = {}, []
    for i, (ident, label, tip) in enumerate(every):
        b = win.button(label, lambda ident=ident: end(ident), "<Control>%d" % (i + 1) if i < 9 else None, tip)
        b.get_style_context().add_class("wordup-pill")
        b.show_all()
        wide.append(b.get_preferred_width()[1] + 6)
        buttons[ident] = b
    # They stay on one line. Those that don't fit are in a menu at its end.
    room = (size[0] if sized else 600) - 32
    fitting = len(every)
    if sum(wide) - 6 > room:
        while fitting > 1 and sum(wide[:fitting]) + 150 > room:
            fitting -= 1
    for ident, _, _ in every[:fitting]:
        pills.pack_start(buttons[ident], False, False, 0)
    more = Gtk.MenuButton(tooltip_text="More styles")
    more_label = Gtk.Label(label="More  \u25BE")
    more_label.set_ellipsize(Pango.EllipsizeMode.END)
    more_label.set_max_width_chars(16)
    more.add(more_label)
    more.get_style_context().add_class("wordup-pill")
    if fitting < len(every):
        items = Gtk.Menu()
        for ident, label, _ in every[fitting:]:
            item = Gtk.MenuItem(label=label)
            item.connect("activate", lambda _, ident=ident: end(ident))
            items.append(item)
        items.show_all()
        more.set_popup(items)
        pills.pack_start(more, False, False, 0)
    win.box.pack_start(pills, False, False, 0)

    # The rewrite
    card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
    card.get_style_context().add_class("wordup-card")
    title = Gtk.Label(xalign=0)
    title.set_markup("<b>Suggested rewrite</b>")
    hint = small("Click the text to edit it")
    hint.set_no_show_all(True)
    clean = Gtk.RadioButton.new_with_label(None, "Clean")
    marks = Gtk.RadioButton.new_with_label_from_widget(clean, "Changes")
    views = Gtk.Box()
    views.get_style_context().add_class("linked")
    for b in (clean, marks):
        b.set_mode(False)                        # looks like a button
        views.pack_start(b, False, False, 0)
    top = Gtk.Box(spacing=12)
    top.pack_start(title, False, False, 0)
    top.pack_start(hint, True, True, 0)
    top.pack_end(views, False, False, 0)
    card.pack_start(top, False, False, 0)
    scroll, view = text_area("", False)
    view.set_cursor_visible(True)
    view.set_tooltip_text("Make your final changes here. The AI is not asked again.")
    card.pack_start(scroll, True, True, 0)
    changed, words = small(""), small("")
    bottom = Gtk.Box()
    bottom.pack_start(changed, True, True, 0)
    bottom.pack_end(words, False, False, 0)
    card.pack_start(bottom, False, False, 0)
    win.box.pack_start(card, True, True, 0)

    # The original
    original = small("")
    original.set_ellipsize(Pango.EllipsizeMode.END)
    original.set_max_width_chars(40)
    disclose = Gtk.Button(relief=Gtk.ReliefStyle.NONE)
    disclose.add(original)
    pencil = win.button("", lambda: end("Edit"), "<Control>e", "Change the original, and the AI writes a new version", icon="pencil-symbolic.svg", flat=True)
    win.row(disclose, right=[pencil], stretch=disclose)
    source_scroll, source = text_area("", False, 122)
    source_scroll.get_style_context().add_class("wordup-original")
    source_scroll.set_no_show_all(True)
    source.show()
    win.box.pack_start(source_scroll, False, False, 0)
    win.box.pack_start(Gtk.Separator(), False, False, 0)

    # The bottom
    previous = win.button("", lambda: go(-1), "<Control>bracketleft", "Earlier version", icon="go-previous-symbolic", flat=True)
    following = win.button("", lambda: go(1), "<Control>bracketright", "Later version", icon="go-next-symbolic", flat=True)
    count = small("")
    retry = win.button("Retry", lambda: end("Retry"), "<Control>r", "Same style, different wording")
    copy = win.button("Copy text", lambda: end("Copy"), "<Control>Return", "Copy and close", default=True)
    win.row(*([previous, count, following] if len(versions) > 1 else []), right=[retry, copy])
    about, link = read(os.path.join(SHARED, "note.txt")).split("\n")
    note = Gtk.Label()
    note.set_markup('<small><a href="%s">%s</a></small>' % (GLib.markup_escape_text(link), GLib.markup_escape_text(about)))
    note.get_style_context().add_class("wordup-note")
    note.set_can_focus(False)
    win.box.pack_start(note, False, False, 0)
    buffer = view.get_buffer()
    tags = {"+": buffer.create_tag(background_rgba=Gdk.RGBA(0.2, 0.78, 0.35, 0.3)),
            "-": buffer.create_tag(foreground="#d0342c", strikethrough=True)}

    # Clean is the usual view. After Grammar, the changes are what you want to see.
    def memory():
        return path("changes-grammar.txt" if current()[0] == "grammar" else "changes.txt")

    def wants_marks():
        return (read(memory()) or ("on" if current()[0] == "grammar" else "off")) == "on"

    def show_counts(text):
        pieces = state["pieces"]
        n = count_words(text)
        # A word for another is one change.
        c = sum(1 for i, (kind, _) in enumerate(pieces or []) if kind != " "
                and not (kind == "+" and i > 0 and pieces[i - 1][0] == "-"))
        changed.set_text("Too different to compare" if pieces is None else
                         "No changes" if c == 0 else "1 change" if c == 1 else "%d changes" % c)
        words.set_text("1 word" if n == 1 else "%d words" % n)

    def shown(version):
        """Spaces and line breaks around the text are copied, but not shown until the person types some."""
        return version[3] if len(version) > 3 else version[2].strip()

    def keep():
        version, typed = current(), content(view)
        if state["marked"] or not typed.strip() or typed == shown(version):
            return
        def edges(text):
            return text[:len(text) - len(text.lstrip())], text[len(text.rstrip()):]
        before = version[4] if len(version) > 3 else version[2]          # as the AI wrote it
        (start, stop), (first, last) = edges(typed), edges(before)
        version[2] = (start or first) + typed.strip() + (stop or last)
        version[3:] = [typed, before]

    def draw():
        state["drawing"] = True
        style, before, text = current()[:3]
        before, text = before.strip(), shown(current())
        state["pieces"] = changes(before, text)
        state["marked"] = marked = state["marked"] and state["pieces"] is not None
        buffer.set_text("")
        for kind, piece in state["pieces"] if marked else [(" ", text)]:
            word = piece.strip()
            space = piece[:len(piece) - len(piece.lstrip())]
            if kind in tags:
                buffer.insert(buffer.get_end_iter(), space)
                buffer.insert_with_tags(buffer.get_end_iter(), word, tags[kind])
                buffer.insert(buffer.get_end_iter(), piece[len(space) + len(word):])
            else:
                buffer.insert(buffer.get_end_iter(), piece)
        view.set_editable(not marked)
        hint.set_visible(not marked)
        (marks if marked else clean).set_active(True)
        marks.set_sensitive(state["pieces"] is not None)
        show_counts(text)
        hidden = [label for ident, label, _ in every[fitting:] if ident == style]
        more_label.set_text("%s  \u25BE" % (hidden[0] if hidden else "More"))
        for on, b in [(ident == style, b) for ident, b in buttons.items()] + [(bool(hidden), more)]:
            context = b.get_style_context()
            (context.add_class if on else context.remove_class)("wordup-on")
        original.set_text("\u25BE  Original text" if state["open"] else "\u25B8  Original:  " + " ".join(before.split())[:300])
        source.get_buffer().set_text(before)
        source_scroll.set_visible(state["open"])
        count.set_text("%d / %d" % (state["at"], len(versions)))
        previous.set_sensitive(state["at"] > 1)
        following.set_sensitive(state["at"] < len(versions))
        state["drawing"] = False

    def fit():
        def now():
            width = win.get_size()[0]
            state["asked"] = (width, win.get_child().get_preferred_height_for_width(width)[1])
            win.resize(*state["asked"])
            state["shown"] = True
        if not sized and state.get("size", state["asked"]) == state["asked"]:
            GLib.timeout_add(30, now)            # once the text has found its lines

    def go(step):
        if 1 <= state["at"] + step <= len(versions):
            keep()
            state["at"] += step
            state["marked"] = wants_marks()
            draw()
            fit()

    def mark(on):
        keep()
        state["marked"] = on
        write(memory(), "on" if on else "off")
        draw()
        fit()

    def unfold(_):
        keep()
        state["open"] = not state["open"]
        write(path("original.txt"), "open" if state["open"] else "")
        draw()
        fit()

    def typed(_):
        if not state["drawing"]:
            state["pieces"] = changes(current()[1].strip(), content(view).strip())
            marks.set_sensitive(state["pieces"] is not None)
            show_counts(content(view))
            fit()

    def key(_, event):
        # Return copies, except while the person is writing in the text.
        control = event.state & Gdk.ModifierType.CONTROL_MASK
        number = event.keyval - Gdk.KEY_1
        if control and fitting <= number < min(9, len(every)):       # those in the menu
            end(every[number][0])
            return True
        if control and event.keyval in (Gdk.KEY_d, Gdk.KEY_D):
            if state["pieces"] is not None:
                mark(not state["marked"])
            return True
        if event.keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter) and not control and not (view.has_focus() and not state["marked"]):
            end("Copy")
            return True
        return False

    def moved(_, event):
        state["size"] = (event.width, event.height)
        return False

    marks.connect("toggled", lambda b: None if state["drawing"] else mark(b.get_active()))
    disclose.connect("clicked", unfold)
    buffer.connect("changed", typed)
    win.connect("key-press-event", key)
    win.connect("configure-event", moved)
    state["marked"] = wants_marks()
    draw()
    if sized:
        win.resize(*size)
        state.update(asked=tuple(size), shown=True)
    else:
        fit()
    answer = win.show_and_wait(copy)
    # A size that wasn't asked for here comes from the person.
    if state.get("shown") and state.get("size", state["asked"]) != state["asked"]:
        write(path("size.txt"), "%d %d" % state["size"])
    return answer


def edit(path, text):
    win = Window("Edit original text", 520)
    win.box.pack_start(small("Change your original text. The AI then writes a new version of it."), False, False, 0)
    scroll, view = text_area(text, True)
    win.box.pack_start(scroll, True, True, 0)

    def save():
        if content(view).strip():
            write_exactly(path, content(view))       # with its spaces and line breaks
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
    add("First rewrite (the popup has buttons for the others)", first)
    language = Gtk.ComboBoxText.new_with_entry()
    fill(language, LANGUAGES, read(path("language.txt")) or SAME)
    add("Write in (pick a language, or type one). Grammar never translates.", language)
    # One text box for the instructions of all styles that can be changed: the common ones, then your own.
    common = {"name": "Normal, Shorter, Formal, Friendlier and Natural", "text": read(path("style.txt"))}
    mine = [{"id": ident, "name": label, "text": read(path("styles", ident + ".txt"))} for ident, label in MINE]
    state.update(editing=common, first=read(path("first-style.txt")) or STYLES[0][0], filling=False)
    which = Gtk.ComboBoxText()
    add("How to rewrite in", which)
    title = Gtk.Entry(placeholder_text="Name of your style", max_length=24)
    remove = win.button("Remove", lambda: remove_style())
    win.row(title, right=[remove], stretch=title)
    scroll, style = text_area("", True, 160)
    win.box.pack_start(scroll, True, True, 0)

    def choices():
        return [(i[0], i[1]) for i in STYLES] + [(m["id"], m["name"]) for m in mine]

    def keep_style():
        state["first"] = first.get_active_id() or STYLES[0][0]
        editing = state["editing"]
        editing["text"] = content(style)
        if editing is common:
            return
        wanted = " ".join(title.get_text().split()) or "My style"
        taken = [name for ident, name in choices() if ident != editing["id"]]
        name, n = wanted, 2
        while name in taken:
            name, n = "%s %d" % (wanted, n), n + 1
        editing["name"] = name

    def show_styles():
        state["filling"] = True
        first.remove_all()
        for ident, label in choices():
            first.append(ident, label)
        if not first.set_active_id(state["first"]):
            first.set_active(0)
        which.remove_all()
        for m in [common] + mine:
            which.append_text(m["name"])
        if len(mine) < MOST_STYLES:
            which.append_text("New style...")
        editing = state["editing"]
        which.set_active(0 if editing is common else mine.index(editing) + 1)
        title.set_text("" if editing is common else editing["name"])
        title.set_sensitive(editing is not common)
        remove.set_sensitive(editing is not common)
        style.get_buffer().set_text(editing["text"])
        state["filling"] = False

    def pick_style(_):
        if state["filling"]:
            return
        picked = which.get_active()
        keep_style()
        if picked > len(mine):
            last = max([int(m["id"][3:]) for m in mine if m["id"][3:].isdigit()] or [0])
            new = {"id": "my-%d" % (last + 1), "name": "", "text": read(os.path.join(SHARED, "styles", "normal.txt"))}
            mine.append(new)
            state["editing"] = new
            title.set_text("My style")
            style.get_buffer().set_text(new["text"])
            keep_style()                  # gives it a name that is free
        else:
            state["editing"] = common if picked == 0 else mine[picked - 1]
        show_styles()
        (style if state["editing"] is common else title).grab_focus()

    def remove_style():
        keep_style()
        mine.remove(state["editing"])
        state["editing"] = common
        show_styles()

    show_styles()
    which.connect("changed", pick_style)

    def save(answer):
        keep_model()
        keep_style()
        for ident, name in models.items():
            write(path("models", ident + ".txt"), name)
        name = " ".join(language.get_child().get_text().split())
        write(path("language.txt"), "" if name == SAME else name)
        write(path("first-style.txt"), state["first"])
        write(path("custom.txt"), custom.get_text())
        if common["text"].strip():
            write(path("style.txt"), common["text"])
        for m in mine:
            write(path("styles", m["id"] + ".txt"), m["text"].strip() or common["text"])
        write(path("styles.tsv"), "\n".join("%s\t%s" % (m["id"], m["name"]) for m in mine))
        write(path("provider.txt"), state["id"])
        win.finish(answer)

    ok = win.button("Save", lambda: save("Saved"), default=True)
    win.row(win.button("Save and sign in", lambda: save("Connect")),
            right=[win.button("Cancel", lambda: win.finish("Close")), ok])
    return win.show_and_wait(ok)


def main(args):
    if args[0] == "test":                 # is everything here? Draws nothing
        return "ok" if len(STYLES) > 1 and len(LANGUAGES) > 1 and read(os.path.join(SHARED, "note.txt")) else sys.exit(1)
    GLib.set_prgname("wordup")
    css = Gtk.CssProvider()
    css.load_from_data(b".wordup-text, .wordup-text text { background: transparent; font-size: 1.15em; } "
                       b".wordup-note link { color: alpha(@theme_fg_color, 0.55); } "
                       b".wordup-pill { padding: 2px 11px; border: none; border-radius: 7px; background: alpha(@theme_fg_color, 0.08); box-shadow: none; } "
                       b".wordup-pill.wordup-on { background: alpha(@theme_selected_bg_color, 0.22); color: @theme_selected_bg_color; font-weight: bold; } "
                       b".wordup-card { background: @theme_base_color; border: 1px solid alpha(@theme_fg_color, 0.15); border-radius: 10px; padding: 10px; } "
                       b".wordup-original { background: alpha(@theme_fg_color, 0.06); border-radius: 8px; padding: 8px; } "
                       b".wordup-menu button { border-color: transparent; background: none; box-shadow: none; padding: 2px 6px; }")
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
