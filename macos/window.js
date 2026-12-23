// osascript -l JavaScript window.js busy <message>                       -> Close if cancelled. Also notes the app in front
// osascript -l JavaScript window.js error <AI name> <text>               -> Retry, Connect, Settings or Close
// osascript -l JavaScript window.js result <AI name> <n> <style> <original> <text>...  -> a word and the version on screen,
//     such as "Copy 2". The word is Copy, Retry, Edit, Settings, Close or a style.
// osascript -l JavaScript window.js edit <file> <text>                  -> Saved (in the file) or Close
// osascript -l JavaScript window.js message <title> <text>               -> Close
// osascript -l JavaScript window.js test                                 -> ok, without drawing anything
// osascript -l JavaScript window.js settings <folder> <id|name|installed>...   -> Saved, Connect or Close
ObjC.import('Cocoa');

let app, handler, delegate = {};               // delegate: what to do when the window or text changes
const actions = {};       // tag -> what to do without closing the window
const CLOSE = 1, RETRY = 2, COPY = 3, SETTINGS = 4, CONNECT = 5, PREVIOUS = 6, NEXT = 7, EDIT = 8, PICK = 9,
  NOTE = 11, PICK_STYLE = 12, REMOVE_STYLE = 13, VIEW = 14, ORIGINAL = 15, PICK_LANGUAGE = 16, TOGGLE = 17, MORE = 18, REPLACE = 19;
const WIDTHS = [68, 70, 68, 80, 78, 86, 72]; // of the style buttons
const SOLID = 0.85;                          // how solid the windows are: 1 is only frosted, less lets more through
const MOST_STYLES = 8;                       // of your own
let STYLES = [], MINE = [], LANGUAGES = [], SAME = '';

function env(name) { return $.NSProcessInfo.processInfo.environment.objectForKey($(name)).js; }

// The styles and languages are shared by all platforms.
function loadShared() {
  const dir = env('WORDUP_APP') + '/shared/';
  STYLES = readFile(dir + 'styles.tsv').split('\n').filter(function (l) { return l[0] !== '#'; }).map(function (l, i) {
    const p = l.split('\t');
    return { id: p[0], name: p[1], tip: p[2], tag: 20 + i, w: WIDTHS[i] || 70 };
  });
  LANGUAGES = readFile(dir + 'languages.txt').split('\n');
  SAME = LANGUAGES[0];
  // Your own styles are next to the other settings.
  const own = env('WORDUP_DIR');
  MINE = !own ? [] : readFile(own + '/styles.tsv').split('\n').filter(Boolean).map(function (l, i) {
    const p = l.split('\t');
    return { id: p[0], name: p[1], tip: 'Your own style: ' + p[1], tag: 40 + i, text: readFile(own + '/styles/' + p[0] + '.txt') };
  });
}

function start() {
  app = $.NSApplication.sharedApplication;
  app.setActivationPolicy(1);                    // no Dock icon
  ObjC.registerSubclass({
    name: 'RewriteHandler',
    methods: {
      'act:': {
        types: ['void', ['id']],
        implementation: function (sender) {
          const tag = Number(sender.tag);
          if (actions[tag]) actions[tag](); else app.stopModalWithCode(tag);
        }
      },
      'windowDidResize:': { types: ['void', ['id']], implementation: function () { if (delegate.resize) delegate.resize(); } },
      'windowDidEndLiveResize:': { types: ['void', ['id']], implementation: function () { if (delegate.resized) delegate.resized(); } },
      'textDidChange:': { types: ['void', ['id']], implementation: function () { if (delegate.text) delegate.text(); } }
    }
  });
  handler = $.RewriteHandler.alloc.init;
  // Cmd+C, Cmd+V and so on only work if the app has an Edit menu.
  const bar = $.NSMenu.alloc.init, item = $.NSMenuItem.alloc.init;
  const edit = $.NSMenu.alloc.initWithTitle($('Edit'));
  [['Undo', 'undo:', 'z'], ['Cut', 'cut:', 'x'], ['Copy', 'copy:', 'c'], ['Paste', 'paste:', 'v'], ['Select All', 'selectAll:', 'a']]
    .forEach(function (m) { edit.addItemWithTitleActionKeyEquivalent($(m[0]), m[1], $(m[2])); });
  const close = $.NSMenuItem.alloc.initWithTitleActionKeyEquivalent($('Close'), 'act:', $('w'));
  close.setTag(CLOSE);
  close.setTarget(handler);
  edit.addItem(close);
  bar.addItem(item);
  bar.setSubmenuForItem(edit, item);
  app.setMainMenu(bar);
}

function titleBar() { return $.NSWindow.frameRectForContentRectStyleMask($.NSMakeRect(0, 0, 100, 100), 1 | 2).size.height - 100; }

function makeWindow(title, w, h, resizable) {
  // The background goes on behind the title bar, so the window is higher by that much.
  const bar = titleBar();
  const all = $.NSMakeRect(0, 0, w, h + bar);
  const win = $.NSPanel.alloc.initWithContentRectStyleMaskBackingDefer(all, 1 | 2 | (1 << 15) | (resizable ? 8 : 0), 2, false);
  win.setTitlebarAppearsTransparent(true);
  // Frosted glass behind everything else. "Reduce transparency" in System Settings makes it solid.
  const glass = $.NSVisualEffectView.alloc.initWithFrame(all);
  glass.setMaterial(13);                         // the material of floating panels, clearer than that of windows
  glass.setBlendingMode(0);                      // shows what is behind the window
  glass.setState(1);                             // also while another app is in front
  glass.setAutoresizingMask(2 | 16);
  if (!$.NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency) {
    win.setOpaque(false);
    win.setBackgroundColor($.NSColor.clearColor);
    glass.setAlphaValue(SOLID);
  }
  win.contentView.addSubview(glass);
  // The standard red button, wired to the same action as Close and Cancel.
  const red = win.standardWindowButton(0);
  red.setTag(CLOSE);
  red.setTarget(handler);
  red.setAction('act:');
  win.setTitle($(title));
  win.setLevel(3);                               // float above other windows
  win.setCollectionBehavior(2 | 256);            // show on the current screen, full screen included
  win.setHidesOnDeactivate(false);
  place(win);
  return win;
}

// Open where the person last left the window, else in the middle of the screen.
function positionFile() {
  return env('WORDUP_DIR') + '/position.txt';
}
function place(win) {
  win.center;
  try {
    const p = readFile(positionFile()).split(' ').map(Number), size = win.frame.size;
    if (p.length !== 2 || p.some(isNaN)) return;
    const screens = $.NSScreen.screens;
    for (let i = 0; i < Number(screens.count); i++) {
      const v = screens.objectAtIndex(i).visibleFrame, o = v.origin, z = v.size;
      if (p[0] < o.x || p[0] > o.x + z.width - 100 || p[1] < o.y + 40 || p[1] > o.y + z.height + 1) continue;
      win.setFrameTopLeftPoint($.NSMakePoint(Math.min(p[0], o.x + z.width - size.width), Math.max(p[1], o.y + size.height)));
      return;
    }
  } catch (e) { /* the middle is fine */ }
}
function rememberPlace(win) {
  try {
    const f = win.frame;
    writeFile(positionFile(), Math.round(f.origin.x) + ' ' + Math.round(f.origin.y + f.size.height));
  } catch (e) { /* not important */ }
}

function addButton(win, title, tag, x, y, w, h, key) {
  const b = $.NSButton.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
  b.setTitle($(title));
  b.setBezelStyle(1);
  b.setTag(tag);
  b.setTarget(handler);
  b.setAction('act:');
  if (key) b.setKeyEquivalent($(key));
  win.contentView.addSubview(b);
  return b;
}

// A button that also answers to Command and a key, and says so when you point at it.
function withKey(button, key, tip) {
  button.setKeyEquivalent($(key));
  button.setKeyEquivalentModifierMask(1 << 20);
  button.setToolTip($(tip + '  (\u2318' + key.toUpperCase() + ')'));
  return button;
}

// A standard macOS symbol, a drawing from shared/icons (a name with a dot),
// or a character on systems older than macOS 11.
function addIcon(win, symbol, fallback, tag, x, y, w, h, key, tip) {
  const b = addButton(win, '', tag, x, y, w, h, '');
  let image = null;
  try {
    if (/\.pdf$/.test(symbol)) {
      image = $.NSImage.alloc.initWithContentsOfFile($(env('WORDUP_APP') + '/shared/icons/' + symbol));
      image.setTemplate(true);                   // takes the color of the button, in light and dark
      image.setAccessibilityDescription($(tip));
    } else {
      image = $.NSImage.imageWithSystemSymbolNameAccessibilityDescription($(symbol), $(tip));
    }
  } catch (e) { /* older macOS */ }
  if (image && !image.isNil()) {
    b.setImage(image);
    b.setImagePosition(1);                       // the image alone
  } else {
    b.setTitle($(fallback));
  }
  return withKey(b, key, tip);
}

// Nothing to see, but it lets Esc close the window.
function addEscape(win) {
  addButton(win, '', CLOSE, 0, 0, 1, 1, '\u001b').setTransparent(true);
}

function addLabel(win, text, x, y, w, h) {
  const f = $.NSTextField.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
  f.setStringValue($(text));
  f.setEditable(false);
  f.setSelectable(false);
  f.setBezeled(false);
  f.setDrawsBackground(false);
  f.setTextColor($.NSColor.secondaryLabelColor);
  f.setFont($.NSFont.systemFontOfSize(11));
  win.contentView.addSubview(f);
  return f;
}

function addField(win, text, x, y, w, h) {
  const f = $.NSTextField.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
  f.setStringValue($(text));
  win.contentView.addSubview(f);
  return f;
}

// A dropdown that also takes a typed answer.
function addCombo(win, x, y, w, h) {
  const c = $.NSComboBox.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
  c.setNumberOfVisibleItems(14);
  c.setCompletes(true);
  win.contentView.addSubview(c);
  return c;
}
function fillCombo(combo, items, value) {
  combo.removeAllItems;
  items.forEach(function (i) { combo.addItemWithObjectValue($(i)); });
  combo.setStringValue($(value));
}

function addText(win, text, x, y, w, h, editable) {
  const scroll = $.NSScrollView.alloc.initWithFrame($.NSMakeRect(x, y, w, h));
  scroll.setHasVerticalScroller(true);
  scroll.setAutohidesScrollers(true);
  scroll.setBorderType(editable ? 2 : 0);
  scroll.setDrawsBackground(editable);
  const t = $.NSTextView.alloc.initWithFrame($.NSMakeRect(0, 0, w - 4, h));
  t.setRichText(false);
  t.setMinSize($.NSMakeSize(0, h));
  t.setMaxSize($.NSMakeSize(1e7, 1e7));          // grow and scroll with long text
  t.setVerticallyResizable(true);
  t.setAllowsUndo(true);
  t.setString($(text));
  t.setEditable(editable);
  t.setSelectable(true);
  t.setDrawsBackground(editable);
  t.setTextColor($.NSColor.labelColor);
  t.setFont($.NSFont.systemFontOfSize(14));
  scroll.setDocumentView(t);
  win.contentView.addSubview(scroll);
  return t;
}

function show(win, noFocus) {
  app.activateIgnoringOtherApps(true);
  win.makeKeyAndOrderFront($());
  // docs/screenshots.sh takes a picture of the window with this number.
  if (env('WORDUP_WINDOW')) writeFile(env('WORDUP_WINDOW'), String(win.windowNumber));
  if (noFocus) win.makeFirstResponder($());      // so that Return presses the main button instead of typing
  const code = Number(app.runModalForWindow(win));
  rememberPlace(win);
  win.orderOut($());
  return code;
}

function readFile(path) {
  const s = $.NSString.stringWithContentsOfFileEncodingError($(path), 4, null);
  return s.isNil() ? '' : s.js.trim();
}
function writeFile(path, text) { writeExactly(path, text.trim() + '\n'); }
function writeExactly(path, text) {
  if (!$(text).writeToFileAtomicallyEncodingError($(path), true, 4, null)) throw new Error('Could not write ' + path);
}

function addTop(win, text, w, h) {
  const label = addLabel(win, text, 18, h - 28, w - 70, 16);
  addIcon(win, 'gearshape', '\u2699\uFE0E', SETTINGS, w - 42, h - 31, 24, 22, ',', 'Settings').setBordered(false);
  return label;
}

function textHeight(text, width, most) {
  const inLine = Math.floor((width || 486) / 7.84);
  // Chinese, Japanese and Korean characters are about twice as wide.
  const lines = text.split('\n').reduce(function (n, l) {
    const wide = (l.match(/[\u1100-\u11FF\u2E80-\uD7AF\uF900-\uFAFF\uFF00-\uFF60]/g) || []).length;
    return n + Math.max(1, Math.ceil((l.length + wide) / inLine));
  }, 0);
  return Math.min(most || 360, lines * 19 + 8);
}

// ---- Which words changed between the original and the rewrite. linux/changes.py and
// windows/src/Changes.cs do the same, and tests/changes.tsv holds examples that all three must pass.
const PUNCTUATION = '!-/:-@\\[-`{-~\\u2018\\u2019\\u201c\\u201d\\u00ab\\u00bb\\u2026\\u2013\\u2014\\u3001\\u3002\\uff01\\uff0c\\uff1f';
const CJK = '\\u3040-\\u30ff\\u3400-\\u9fff\\uf900-\\ufaff';
const WORD = '[^\\s' + PUNCTUATION + CJK + ']+';
// A word (with - ' . _ / @ : inside it), one Chinese or Japanese character, or one sign. Then the space after it.
const UNIT = '(' + WORD + "(?:['\\u2019._@/:-]+" + WORD + ')*|\\S)(\\s*)';

// [[' ', kept], ['-', removed], ['+', added], ...], or null if comparing says nothing useful.
function changes(before, after) {
  function split(text) {
    const found = [], unit = new RegExp(UNIT, 'g');
    for (let m = unit.exec(text); m; m = unit.exec(text)) found.push(m);
    return found;
  }
  const a = split(before), b = split(after), n = a.length, m = b.length;
  if (n * m > 4000000) return null;
  const best = [];
  for (let i = 0; i <= n; i++) best.push(new Int32Array(m + 1));
  for (let i = n - 1; i >= 0; i--) {
    for (let j = m - 1; j >= 0; j--) {
      best[i][j] = a[i][1] === b[j][1] ? best[i + 1][j + 1] + 1 : Math.max(best[i + 1][j], best[i][j + 1]);
    }
  }
  if (best[0][0] * 5 < m) return null;           // nearly all of it is new, as in a translation
  // What happened to each word: [kind, old word, new word]
  const steps = [];
  for (let i = 0, j = 0; i < n || j < m;) {
    if (i < n && j < m && a[i][1] === b[j][1]) steps.push([' ', a[i++], b[j++]]);
    else if (j === m || (i < n && best[i + 1][j] >= best[i][j + 1])) steps.push(['-', a[i++], null]);
    else steps.push(['+', null, b[j++]]);
  }

  const parts = [], start = /^\s*/.exec(after)[0];
  let removed = '', added = '';
  let gap = false, space = false;                // was there a space before what was removed?
  if (start) parts.push([' ', start]);
  function flush() {
    if (removed) {
      removed = removed.replace(/\s+/g, ' ');
      if (added && !/ $/.test(removed)) removed += ' ';
      if (gap && parts.length && !/\s$/.test(parts[parts.length - 1][1])) removed = ' ' + removed;
      parts.push(['-', removed]);
    }
    if (added) parts.push(['+', added]);
    removed = added = '';
  }
  sentences(steps).forEach(function (sentence) {
    sentence.forEach(function (s) {
      if (s[0] === ' ') {
        flush();
        const last = parts[parts.length - 1];
        if (last && last[0] === ' ') last[1] += s[2][0]; else parts.push([' ', s[2][0]]);
      } else if (s[0] === '-') {
        if (!removed) gap = space;
        removed += s[1][0];
      } else {
        added += s[2][0];
      }
      if (s[1]) space = s[1][2] !== '';
    });
    flush();
  });
  return parts;
}

// The steps, sentence by sentence. One that was mostly rewritten is shown whole, the old one and then
// the new one, because single words in many colors are hard to read.
function sentences(steps) {
  const found = [];
  let sentence = [];
  steps.forEach(function (step, k) {
    sentence.push(step);
    if (k < steps.length - 1 && !(step[0] === ' ' && /^[.!?\u2026\u3002\uff01\uff1f]$/.test(step[1][1]))) return;
    const before = sentence.filter(function (s) { return s[1]; }), after = sentence.filter(function (s) { return s[2]; });
    const kept = sentence.filter(function (s) { return s[0] === ' '; }).length;
    const runs = sentence.filter(function (s, i) { return s[0] !== ' ' && (i === 0 || sentence[i - 1][0] === ' '); }).length;
    if (runs >= 3 && kept * 2 < Math.max(before.length, after.length)) {
      sentence = before.map(function (s) { return ['-', s[1], null]; }).concat(after.map(function (s) { return ['+', null, s[2]]; }));
    }
    found.push(sentence);
    sentence = [];
  });
  return found;
}

// The app that the text comes from is still in front here. Replace goes back to it.
function rememberApp() {
  const file = env('WORDUP_TMP') + '/target', front = $.NSWorkspace.sharedWorkspace.frontmostApplication;
  if (!env('WORDUP_TMP') || readFile(file) || front.isNil() || front.bundleIdentifier.isNil()) return;
  try { writeFile(file, Number(front.processIdentifier) + '\n' + front.bundleIdentifier.js); } catch (e) { /* no Replace, then */ }
}

function showMessage(title, text) {
  const w = 460, th = textHeight(text, w - 40), win = makeWindow(title, w, th + 72);
  addText(win, text, 15, 54, w - 30, th, false);
  addEscape(win);
  addButton(win, 'OK', COPY, w - 110, 14, 90, 30, '\r');
  show(win);
  return 'Close';
}

function showBusy(message) {
  const win = makeWindow('WordUp', 300, 56);
  const spin = $.NSProgressIndicator.alloc.initWithFrame($.NSMakeRect(16, 20, 16, 16));
  spin.setStyle(1);
  spin.setControlSize(1);
  spin.startAnimation($());
  win.contentView.addSubview(spin);
  addLabel(win, message, 42, 20, 160, 16);
  addButton(win, 'Cancel', CLOSE, 206, 13, 84, 30, '');
  // No activate here: the app you are in keeps the keyboard until the result shows.
  win.orderFrontRegardless;
  rememberApp();
  app.runModalForWindow(win);
  return 'Close';
}

function showError(name, text) {
  const w = 520, th = textHeight(text), h = th + 92;
  const win = makeWindow("Couldn't rewrite", w, h);
  addTop(win, name, w, h);
  addText(win, text, 15, 54, w - 30, th, false);
  addEscape(win);
  addButton(win, 'Sign in', CONNECT, w - 208, 14, 90, 30, '');
  addButton(win, 'Retry', RETRY, w - 110, 14, 90, 30, '\r');
  return { 2: 'Retry', 4: 'Settings', 5: 'Connect' }[show(win)] || 'Close';
}

// Change the original text before rewriting it again.
function showEdit(file, text) {
  const w = 520, th = Math.min(360, Math.max(96, textHeight(text) + 20)), h = th + 96;
  const win = makeWindow('Edit original text', w, h);
  addLabel(win, 'Change your original text. The AI then writes a new version of it.', 18, h - 28, w - 36, 16);
  const view = addText(win, text, 20, 56, w - 40, th, true);
  view.setSelectedRange($.NSMakeRange(text.length, 0));
  win.setInitialFirstResponder(view);
  addButton(win, 'Cancel', CLOSE, w - 208, 14, 90, 30, '\u001b');
  addButton(win, 'Rewrite', COPY, w - 110, 14, 90, 30, '\r').setToolTip($('Rewrite  (\u2318Return)'));
  // Return alone makes a new line in the text, so Command and Return does the same as the button.
  const quick = addButton(win, '', COPY, 0, 0, 1, 1, '\r');
  quick.setKeyEquivalentModifierMask(1 << 20);
  quick.setTransparent(true);
  if (show(win) !== COPY || !view.string.js.trim()) return 'Close';
  writeExactly(file, view.string.js);             // with its spaces and line breaks
  return 'Saved';
}

// The text on screen, with the changes marked or without. The spaces around a changed word stay unmarked.
function drawText(view, pieces) {
  view.setString($(pieces.map(function (p) { return p[1]; }).join('')));
  const store = view.textStorage, everything = $.NSMakeRange(0, Number(store.length));
  // The names of these attributes are their values in AppKit.
  store.removeAttributeRange($('NSBackgroundColor'), everything);
  store.removeAttributeRange($('NSStrikethrough'), everything);
  store.addAttributeValueRange($('NSColor'), $.NSColor.labelColor, everything);
  store.addAttributeValueRange($('NSFont'), $.NSFont.systemFontOfSize(14), everything);
  let from = 0;
  pieces.forEach(function (p) {
    const words = p[1].trim();
    const range = $.NSMakeRange(from + p[1].indexOf(words), words.length);
    from += p[1].length;
    if (p[0] === '+') store.addAttributeValueRange($('NSBackgroundColor'), $.NSColor.systemGreenColor.colorWithAlphaComponent(0.25), range);
    if (p[0] === '-') {
      store.addAttributeValueRange($('NSStrikethrough'), $(1), range);
      store.addAttributeValueRange($('NSColor'), $.NSColor.systemRedColor, range);
    }
  });
}

// A rounded box. It only draws, so what belongs in it is added after it and lies on top.
function addBox(win, radius, fill, border) {
  const b = $.NSBox.alloc.initWithFrame($.NSMakeRect(0, 0, 10, 10));
  b.setBoxType(4);                               // the kind with colors of its own
  b.setTitlePosition(0);
  b.setCornerRadius(radius);
  b.setBorderWidth(border ? 1 : 0);
  if (border) b.setBorderColor(border);
  b.setFillColor(fill);
  win.contentView.addSubview(b);
  return b;
}

// A menu that shows its choice as plain text with a small arrow.
function addMenu(win, items, chosen, tag, tip) {
  const m = $.NSPopUpButton.alloc.initWithFramePullsDown($.NSMakeRect(0, 0, 10, 10), false);
  items.forEach(function (i) { m.addItemWithTitle($(i)); });
  m.selectItemAtIndex(Math.max(0, items.indexOf(chosen)));
  m.setBordered(false);
  m.setFont($.NSFont.systemFontOfSize(13));
  m.setToolTip($(tip));
  m.setTag(tag);
  m.setTarget(handler);
  m.setAction('act:');
  win.contentView.addSubview(m);
  return m;
}

function plainButton(win, title, tag, size, color) {
  const b = addButton(win, title, tag, 0, 0, 10, 10, '');
  b.setBordered(false);
  b.setFont($.NSFont.systemFontOfSize(size));
  tint(b, color);
  return b;
}
function tint(button, color) {
  try { button.setContentTintColor(color); } catch (e) { /* before macOS 10.14 */ }
}

function showResult(name, at, versions) {
  const dir = env('WORDUP_DIR'), gray = $.NSColor.secondaryLabelColor;
  const all = STYLES.concat(MINE);

  // The size that the person gave the window, else one that fits the text.
  const size = readFile(dir + '/size.txt').split(' ').map(Number);
  const sized = size.length === 2 && size[0] >= 520 && size[1] >= 40;
  let w = sized ? size[0] : 600, wanted = sized ? size[1] : 0;
  let open = readFile(dir + '/original.txt') === 'open';

  // Styles stay on one line. Those that don't fit are in a menu at its end.
  const widths = all.map(function (s) { return s.w || Math.min(160, 26 + Math.ceil(s.name.length * 6.6)); });
  function moreWidth(shown) {
    const hidden = all.slice(shown).find(function (s) { return s.id === current().style; });
    return hidden ? Math.min(170, 44 + Math.ceil(hidden.name.length * 7)) : 74;
  }
  function howMany(width) {
    function room(n) { return widths.slice(0, n).reduce(function (sum, sw) { return sum + sw + 6; }, -6); }
    if (room(all.length) <= width - 40) return all.length;
    let n = all.length - 1;
    while (n > 1 && room(n) + 6 + moreWidth(n) > width - 40) n -= 1;
    return n;
  }
  function current() { return versions[at - 1]; }
  function originalHeight() { return open ? textHeight(current().original.trim(), w - 64, 122) + 14 : 0; }
  // Everything but the text itself
  function fixed() { return 274 + (open ? originalHeight() + 8 : 0); }

  const win = makeWindow('WordUp', w, fixed() + 60, true), bar = titleBar();
  win.setContentMinSize($.NSMakeSize(520, 380));

  // ---- The AI and the language
  const connected = readFile(dir + '/connected.txt').split('\n').map(function (l) { return l.split('|'); })
    .filter(function (p) { return p[2] === '1' && (p[0] !== 'custom' || readFile(dir + '/custom.txt')); });
  const ai = readFile(dir + '/provider.txt'), here = connected.find(function (p) { return p[0] === ai; });
  const menu = addMenu(win, here ? connected.map(function (p) { return p[1]; }) : [name], here ? here[1] : name, PICK, 'The AI. Another one rewrites your text again');
  const tongue = readFile(dir + '/language.txt') || SAME;
  const tongues = LANGUAGES.indexOf(tongue) < 0 ? LANGUAGES.concat(tongue) : LANGUAGES;
  const language = addMenu(win, tongues, tongue, PICK_LANGUAGE, 'Write in this language');
  const gear = addIcon(win, 'gearshape', '\u2699\uFE0E', SETTINGS, 0, 0, 24, 22, ',', 'Settings');
  gear.setBordered(false);
  const line = $.NSBox.alloc.initWithFrame($.NSMakeRect(0, 0, 10, 1));
  line.setBoxType(2);                            // a separator
  win.contentView.addSubview(line);

  // ---- Styles
  const heading = addLabel(win, 'Writing style', 0, 0, 10, 16);
  const hint = addLabel(win, '\u2318 1\u2013' + Math.min(9, all.length), 0, 0, 10, 16);
  hint.setAlignment(2);
  const pills = all.map(function () { return addBox(win, 7, $.NSColor.clearColor); });
  const buttons = all.map(function (s, i) {
    const b = plainButton(win, s.name, s.tag, 12, $.NSColor.labelColor);
    b.cell.setLineBreakMode(4);
    if (i < 9) return withKey(b, String(i + 1), s.tip);
    b.setToolTip($(s.tip));
    return b;
  });

  const morePill = addBox(win, 7, $.NSColor.clearColor);
  const more = $.NSPopUpButton.alloc.initWithFramePullsDown($.NSMakeRect(0, 0, 10, 10), true);
  more.setBordered(false);
  more.setToolTip($('More styles'));
  more.setTag(MORE);
  more.setTarget(handler);
  more.setAction('act:');
  win.contentView.addSubview(more);
  let fitting = 0;
  function fillMore() {
    const on = all.slice(fitting).find(function (s) { return s.id === current().style; });
    more.removeAllItems;
    more.addItemWithTitle($(on ? on.name + ' ' : 'More'));      // the first item is what the closed menu shows
    all.slice(fitting).forEach(function (s) { more.addItemWithTitle($(s.name)); });
    more.setFont(on ? $.NSFont.boldSystemFontOfSize(12) : $.NSFont.systemFontOfSize(12));
    tint(more, on ? $.NSColor.controlAccentColor : $.NSColor.labelColor);
    morePill.setFillColor(on ? $.NSColor.controlAccentColor.colorWithAlphaComponent(0.18) : $.NSColor.labelColor.colorWithAlphaComponent(0.07));
  }
  actions[MORE] = function () {
    const picked = all[fitting + Number(more.indexOfSelectedItem) - 1];
    if (picked) app.stopModalWithCode(picked.tag);
  };

  // ---- The rewrite
  const card = addBox(win, 10, $.NSColor.textBackgroundColor.colorWithAlphaComponent(0.8), $.NSColor.separatorColor);
  const suggested = addLabel(win, 'Suggested rewrite', 0, 0, 10, 18);
  suggested.setFont($.NSFont.boldSystemFontOfSize(13));
  suggested.setTextColor($.NSColor.labelColor);
  const hintEdit = addLabel(win, 'Click the text to edit it', 0, 0, 10, 16);
  const view = addText(win, '', 0, 0, w - 56, 60, true), scroll = view.enclosingScrollView;
  scroll.setBorderType(0);
  scroll.setDrawsBackground(false);
  view.setDrawsBackground(false);
  view.setAutoresizingMask(2);
  view.setDelegate(handler);
  view.setToolTip($('Make your final changes here. The AI is not asked again.'));
  const segments = $.NSSegmentedControl.alloc.initWithFrame($.NSMakeRect(0, 0, 140, 24));
  segments.setSegmentCount(2);
  ['Clean', 'Changes'].forEach(function (t, i) {
    segments.setLabelForSegment($(t), i);
    segments.setWidthForSegment(66, i);
  });
  segments.setTag(VIEW);
  segments.setTarget(handler);
  segments.setAction('act:');
  win.contentView.addSubview(segments);
  const changed = addLabel(win, '', 0, 0, 10, 16), words = addLabel(win, '', 0, 0, 10, 16);
  words.setAlignment(2);

  // ---- The original
  const chevron = plainButton(win, '', ORIGINAL, 12, gray);
  chevron.setAlignment(0);
  chevron.cell.setLineBreakMode(4);
  const pencil = addIcon(win, 'pencil.pdf', '\u270E\uFE0E', EDIT, 0, 0, 24, 22, 'e', 'Change the original, and the AI writes a new version');
  pencil.setBordered(false);
  const under = addBox(win, 8, $.NSColor.labelColor.colorWithAlphaComponent(0.06));
  const source = addText(win, '', 0, 0, w - 64, 40, false), sourceScroll = source.enclosingScrollView;
  source.setFont($.NSFont.systemFontOfSize(13));
  source.setAutoresizingMask(2);

  // ---- The bottom
  addEscape(win);
  const line2 = $.NSBox.alloc.initWithFrame($.NSMakeRect(0, 0, 10, 1));
  line2.setBoxType(2);
  win.contentView.addSubview(line2);
  const previous = addIcon(win, 'chevron.left', '\u25C0\uFE0E', PREVIOUS, 0, 0, 24, 24, '[', 'Earlier version');
  const next = addIcon(win, 'chevron.right', '\u25B6\uFE0E', NEXT, 0, 0, 24, 24, ']', 'Later version');
  const count = plainButton(win, '', 0, 12, gray);
  count.setEnabled(false);
  [previous, next].forEach(function (b) { b.setBordered(false); });
  [previous, next, count].forEach(function (b) { b.setHidden(versions.length < 2); });
  function withImage(button, symbol) {
    try {
      const image = $.NSImage.imageWithSystemSymbolNameAccessibilityDescription($(symbol), $(''));
      if (image.isNil()) return;
      button.setImage(image);
      button.setImagePosition(2);                // left of the title
    } catch (e) { /* before macOS 11 */ }
  }
  const retry = withKey(addButton(win, 'Retry', RETRY, 0, 0, 90, 30, ''), 'r', 'Same style, different wording');
  withImage(retry, 'arrow.clockwise');
  const copy = addButton(win, 'Copy text', COPY, 0, 0, 110, 30, '\r');
  copy.setToolTip($('Copy and close  (Return, or \u2318Return while you change the text)'));
  withImage(copy, 'doc.on.doc');
  const canReplace = env('WORDUP_REPLACE') === 'on';
  const swap = canReplace && withKey(addButton(win, 'Replace', REPLACE, 0, 0, 92, 30, ''), 'p', 'Put this in the place of the text you selected');
  const quick = addButton(win, '', COPY, 0, 0, 1, 1, '\r');       // while typing, Return makes a new line
  quick.setKeyEquivalentModifierMask(1 << 20);
  quick.setTransparent(true);
  const toggle = addButton(win, '', TOGGLE, 0, 0, 1, 1, 'd');
  toggle.setKeyEquivalentModifierMask(1 << 20);
  toggle.setTransparent(true);
  const about = readFile(env('WORDUP_APP') + '/shared/note.txt').split('\n');
  const note = plainButton(win, about[0], NOTE, 10, gray);
  note.setToolTip($('Learn more'));
  actions[NOTE] = function () { $.NSWorkspace.sharedWorkspace.openURL($.NSURL.URLWithString($(about[1]))); };

  // ---- Where everything goes, from the top down. Also runs while the window is being resized.
  function layout() {
    const f = win.contentView.frame.size, inside = f.width - 40;
    w = f.width;
    const th = Math.max(30, f.height - bar - fixed());
    let y = bar;
    function put(v, x, dy, width, height) { v.setFrame($.NSMakeRect(x, f.height - y - dy - height, width, height)); }
    // Only as wide as the name on show. The list itself opens as wide as it needs.
    function wide(text) { return Math.min(230, 38 + Math.ceil(text.length * 7.8)); }
    put(menu, 14, 0, wide(here ? here[1] : name), 24);
    const lw = wide(tongue);
    put(language, w - 50 - lw, 0, lw, 24);
    put(gear, w - 44, 0, 24, 24);
    y += 30;
    put(line, 20, 0, inside, 1);
    y += 9;
    put(heading, 18, 0, 200, 16);
    put(hint, w - 120, 0, 102, 16);
    y += 21;
    const n = howMany(w);
    if (n !== fitting) { fitting = n; fillMore(); }
    let x = 20;
    all.forEach(function (s, i) {
      const fits = i < n;
      pills[i].setHidden(!fits);
      buttons[i].setTransparent(!fits);          // not hidden, so that its shortcut still works
      put(pills[i], x, 0, widths[i], 26);
      put(buttons[i], fits ? x : 0, 0, fits ? widths[i] : 1, fits ? 26 : 1);
      if (fits) x += widths[i] + 6;
    });
    [morePill, more].forEach(function (v) {
      v.setHidden(n === all.length);
      put(v, x, 0, moreWidth(n), 26);
    });
    y += 36;
    put(card, 20, 0, inside, th + 66);
    put(suggested, 30, 10, 130, 18);
    put(hintEdit, 160, 11, 160, 16);
    put(segments, w - 172, 7, 140, 24);
    put(scroll, 27, 36, inside - 14, th);
    put(changed, 30, th + 42, 200, 16);
    put(words, w - 230, th + 42, 200, 16);
    y += th + 66 + 8;
    put(chevron, 20, 0, inside - 34, 22);
    put(pencil, w - 44, 0, 24, 22);
    y += 26;
    const oh = originalHeight();
    [under, sourceScroll].forEach(function (v) { v.setHidden(!open); });
    if (open) {
      put(under, 20, 0, inside, oh);
      put(sourceScroll, 27, 7, inside - 14, oh - 14);
      y += oh + 8;
    }
    put(line2, 20, 2, inside, 1);
    y += 11;
    put(previous, 16, 3, 24, 24);
    put(count, 40, 3, 50, 24);
    put(next, 90, 3, 24, 24);
    put(retry, w - (canReplace ? 322 : 226), 0, 92, 30);
    if (canReplace) put(swap, w - 226, 0, 92, 30);
    put(copy, w - 130, 0, 114, 30);
    y += 38;
    put(note, 20, 0, inside, 16);
  }
  function fit() {
    // The higher of clean and marked, so that switching between them doesn't move anything.
    const v = current(), pieces = changes(v.original.trim(), v.text.trim());
    const longest = pieces ? pieces.map(function (p) { return p[1]; }).join('') : v.text.trim();
    const height = bar + fixed() + (wanted || Math.max(44, textHeight(longest, w - 64))), f = win.frame;
    win.setFrameDisplay($.NSMakeRect(f.origin.x, f.origin.y + f.size.height - height, w, height), true);
    layout();
  }

  // ---- What it shows. Clean is the usual view. After Grammar, the changes are what you want to see.
  let marked = false, pieces = null;
  function memory(style) { return dir + (style === 'grammar' ? '/changes-grammar.txt' : '/changes.txt'); }
  function wantsMarks(style) {
    const kept = readFile(memory(style));
    return kept ? kept === 'on' : style === 'grammar';
  }
  function countWords(text) { return (text.match(new RegExp(UNIT, 'g')) || []).filter(function (u) { return !new RegExp('^[\\s' + PUNCTUATION + ']+$').test(u); }).length; }
  function showCounts(text) {
    const n = countWords(text), c = !pieces ? 0 : pieces.filter(function (p, i) {
      return p[0] !== ' ' && !(p[0] === '+' && i > 0 && pieces[i - 1][0] === '-');      // a word for another is one change
    }).length;
    changed.setStringValue($(!pieces ? 'Too different to compare' : c === 0 ? 'No changes' : c === 1 ? '1 change' : c + ' changes'));
    words.setStringValue($(n === 1 ? '1 word' : n + ' words'));
  }
  // The spaces and line breaks around the text are copied, but not shown until the person types some.
  function shown(v) { return v.typed === undefined ? v.text.trim() : v.typed; }
  function keep() {
    const v = current(), typed = view.string.js;
    if (marked || !typed.trim() || typed === shown(v)) return;
    if (v.typed === undefined) v.before = v.text;
    v.text = (/^\s*/.exec(typed)[0] || /^\s*/.exec(v.before)[0]) + typed.trim() + (/\s*$/.exec(typed)[0] || /\s*$/.exec(v.before)[0]);
    v.typed = typed;
  }
  function draw() {
    const v = current(), text = shown(v);
    pieces = changes(v.original.trim(), text);
    marked = marked && pieces !== null;
    drawText(view, marked ? pieces : [[' ', text]]);
    view.setEditable(!marked);
    segments.setSelectedSegment(marked ? 1 : 0);
    segments.setEnabledForSegment(pieces !== null, 1);
    showCounts(text);
    all.forEach(function (s, i) {
      const on = s.id === v.style;
      pills[i].setFillColor(on ? $.NSColor.controlAccentColor.colorWithAlphaComponent(0.18) : $.NSColor.labelColor.colorWithAlphaComponent(0.07));
      buttons[i].setFont(on ? $.NSFont.boldSystemFontOfSize(12) : $.NSFont.systemFontOfSize(12));
      tint(buttons[i], on ? $.NSColor.controlAccentColor : $.NSColor.labelColor);
    });
    fitting = 0;                                 // the menu shows the style that is on, so it may need another width
    const short = v.original.trim().replace(/\s+/g, ' ');
    chevron.setTitle($((open ? '\u25BE  Original text' : '\u25B8  Original:  ' + short.slice(0, 300))));
    source.setString($(v.original.trim()));
    source.setTextColor($.NSColor.labelColor);
    hintEdit.setHidden(marked);
    layout();
    count.setTitle($(at + ' / ' + versions.length));
    previous.setEnabled(at > 1);
    next.setEnabled(at < versions.length);
  }
  function go(step) {
    if (at + step < 1 || at + step > versions.length) return;
    keep();
    at += step;
    marked = wantsMarks(current().style);
    draw();
    fit();
  }
  function mark(on) {
    keep();
    marked = on;
    try { writeFile(memory(current().style), on ? 'on' : 'off'); } catch (e) { /* only this window, then */ }
    draw();
  }
  actions[PREVIOUS] = function () { go(-1); };
  actions[NEXT] = function () { go(1); };
  actions[VIEW] = function () { mark(Number(segments.selectedSegment) === 1); };
  actions[TOGGLE] = function () { if (pieces) mark(!marked); };
  actions[ORIGINAL] = function () {
    keep();
    open = !open;
    try { writeFile(dir + '/original.txt', open ? 'open' : ''); } catch (e) { /* only this window, then */ }
    draw();
    fit();
  };
  // Another AI or language is kept for next time, and rewrites the text right away.
  actions[PICK] = function () {
    const picked = here && connected[Number(menu.indexOfSelectedItem)];
    if (!picked || picked[0] === ai) return;
    writeFile(dir + '/provider.txt', picked[0]);
    app.stopModalWithCode(RETRY);
  };
  actions[PICK_LANGUAGE] = function () {
    const picked = tongues[Number(language.indexOfSelectedItem)];
    if (picked === tongue) return;
    writeFile(dir + '/language.txt', picked === SAME ? '' : picked);
    // Grammar never translates.
    app.stopModalWithCode(current().style === 'grammar' && picked !== SAME ? STYLES[0].tag : RETRY);
  };
  delegate.resize = layout;
  delegate.resized = function () {
    wanted = Math.max(40, Math.round(win.contentView.frame.size.height - bar - fixed()));
    try { writeFile(dir + '/size.txt', Math.round(w) + ' ' + wanted); } catch (e) { /* only this window, then */ }
  };
  delegate.text = function () {
    const v = current(), typed = view.string.js.trim();
    pieces = changes(v.original.trim(), typed);
    segments.setEnabledForSegment(pieces !== null, 1);
    showCounts(typed);
  };
  marked = wantsMarks(current().style);
  draw();
  fit();
  place(win);                                    // now that its size is known
  win.setDelegate(handler);

  const code = show(win, true), style = all.find(function (s) { return s.tag === code; });
  delegate = {};
  keep();
  versions.forEach(function (v, i) { if (v.typed !== undefined) writeExactly(env('WORDUP_TMP') + '/text-' + (i + 1), v.text); });
  return (style ? style.id : { 2: 'Retry', 3: 'Copy', 4: 'Settings', 8: 'Edit', 19: 'Replace' }[code] || 'Close') + ' ' + at;
}

function showSettings(dir, list) {
  const w = 480, h = 594, win = makeWindow('WordUp settings', w, h);
  const current = readFile(dir + '/provider.txt'), models = {};
  list.forEach(function (p) { models[p.id] = readFile(dir + '/models/' + p.id + '.txt'); });

  addLabel(win, 'AI subscription', 18, h - 28, 440, 16);
  const pop = $.NSPopUpButton.alloc.initWithFramePullsDown($.NSMakeRect(14, h - 58, w - 28, 26), false);
  list.forEach(function (p) { pop.addItemWithTitle($(p.name + (p.installed ? '' : ' - not connected'))); });
  let index = Math.max(0, list.findIndex(function (p) { return p.id === current; }));
  pop.selectItemAtIndex(index);
  pop.setTag(PICK);
  pop.setTarget(handler);
  pop.setAction('act:');
  win.contentView.addSubview(pop);

  addLabel(win, 'Model (pick one, or type a name)', 18, h - 84, 440, 16);
  const model = addCombo(win, 18, h - 111, w - 34, 26);
  function fillModels() {
    const id = list[index].id;
    const known = readFile(dir + '/model-lists/' + id + '.txt').split('\n').filter(Boolean);
    fillCombo(model, ['Default'].concat(known), models[id] || 'Default');
  }
  fillModels();
  addLabel(win, 'Your own command, used only with "Other". It gets the prompt on stdin and as "$1".', 18, h - 136, 450, 16);
  const custom = addField(win, readFile(dir + '/custom.txt'), 18, h - 162, w - 36, 24);
  addLabel(win, 'First rewrite (the popup has buttons for the others)', 18, h - 188, 440, 16);
  const first = $.NSPopUpButton.alloc.initWithFramePullsDown($.NSMakeRect(14, h - 218, w - 28, 26), false);
  win.contentView.addSubview(first);
  addLabel(win, 'Write in (pick a language, or type one). Grammar never translates.', 18, h - 242, 440, 16);
  const language = addCombo(win, 18, h - 269, w - 34, 26);
  fillCombo(language, LANGUAGES, readFile(dir + '/language.txt') || SAME);

  // One text box for the instructions of all styles that can be changed: the common ones, then your own.
  addLabel(win, 'How to rewrite in', 18, h - 296, 440, 16);
  const which = $.NSPopUpButton.alloc.initWithFramePullsDown($.NSMakeRect(14, h - 326, w - 28, 26), false);
  which.setTag(PICK_STYLE);
  which.setTarget(handler);
  which.setAction('act:');
  win.contentView.addSubview(which);
  const title = addField(win, '', 18, h - 356, w - 134, 24);
  title.setPlaceholderString($('Name of your style'));
  const remove = addButton(win, 'Remove', REMOVE_STYLE, w - 110, h - 359, 94, 30, '');
  const style = addText(win, '', 18, 104, w - 36, h - 466, true);
  const common = { name: 'Normal, Shorter, Formal, Friendlier and Natural', text: readFile(dir + '/style.txt') };
  const mine = MINE.map(function (s) { return { id: s.id, name: s.name, text: s.text }; });
  let editing = common, firstId = readFile(dir + '/first-style.txt');

  function choices() { return STYLES.concat(mine); }
  function keepStyle() {
    firstId = (choices()[Number(first.indexOfSelectedItem)] || STYLES[0]).id;
    editing.text = style.string.js;
    if (editing === common) return;
    // Menus can't hold the same name twice.
    const wanted = title.stringValue.js.replace(/\s+/g, ' ').trim().slice(0, 24) || 'My style';
    const taken = choices().filter(function (s) { return s !== editing; }).map(function (s) { return s.name; });
    let name = wanted;
    for (let n = 2; taken.indexOf(name) >= 0; n++) name = wanted + ' ' + n;
    editing.name = name;
  }
  function showStyles() {
    first.removeAllItems;
    choices().forEach(function (s) { first.addItemWithTitle($(s.name)); });
    first.selectItemAtIndex(Math.max(0, choices().findIndex(function (s) { return s.id === firstId; })));
    which.removeAllItems;
    [common].concat(mine).forEach(function (s) { which.addItemWithTitle($(s.name)); });
    if (mine.length < MOST_STYLES) which.addItemWithTitle($('New style...'));
    which.selectItemAtIndex(mine.indexOf(editing) + 1);
    title.setStringValue($(editing === common ? '' : editing.name));
    title.setEnabled(editing !== common);
    remove.setEnabled(editing !== common);
    style.setString($(editing.text));
  }
  firstId = firstId || STYLES[0].id;
  showStyles();
  actions[PICK_STYLE] = function () {
    const picked = Number(which.indexOfSelectedItem);
    keepStyle();
    if (picked > mine.length) {
      const last = mine.reduce(function (n, s) { return Math.max(n, Number(s.id.slice(3)) || 0); }, 0);
      editing = { id: 'my-' + (last + 1), name: '', text: readFile(env('WORDUP_APP') + '/shared/styles/normal.txt') };
      mine.push(editing);
      title.setStringValue($('My style'));
      style.setString($(editing.text));
      keepStyle();                               // gives it a name that is free
    } else {
      editing = picked === 0 ? common : mine[picked - 1];
    }
    showStyles();
    win.makeFirstResponder(editing === common ? style : title);
  };
  actions[REMOVE_STYLE] = function () {
    keepStyle();
    mine.splice(mine.indexOf(editing), 1);
    editing = common;
    showStyles();
  };
  const replace = addButton(win, 'Show a Replace button (needs the Accessibility permission)', REPLACE, 16, 74, w - 32, 22, '');
  replace.setButtonType(3);                      // a checkbox
  actions[REPLACE] = function () { /* it only changes its own state, which Save reads */ };
  replace.setState(readFile(dir + '/replace.txt') === 'on' ? 1 : 0);
  replace.setToolTip($('Puts the rewrite in the place of the text you selected, so that you need not paste it'));
  addLabel(win, 'Shortcuts: System Settings > Keyboard > Keyboard Shortcuts > Services', 18, 52, 450, 16);

  const pick = actions[PICK] = function () {
    const m = model.stringValue.js.trim();
    models[list[index].id] = m === 'Default' ? '' : m;
    index = Number(pop.indexOfSelectedItem);
    fillModels();
  };
  addButton(win, 'Cancel', CLOSE, w - 200, 12, 90, 30, '\u001b');
  addButton(win, 'Save', COPY, w - 104, 12, 90, 30, '\r');
  addButton(win, 'Save and sign in', CONNECT, 14, 12, 140, 30, '');
  const code = show(win);
  if (code !== COPY && code !== CONNECT) return 'Close';

  pick();
  keepStyle();
  Object.keys(models).forEach(function (id) { writeFile(dir + '/models/' + id + '.txt', models[id]); });
  const lang = language.stringValue.js.replace(/\s+/g, ' ').trim();
  writeFile(dir + '/language.txt', lang === SAME ? '' : lang);
  writeFile(dir + '/first-style.txt', firstId);
  writeFile(dir + '/custom.txt', custom.stringValue.js);
  writeFile(dir + '/replace.txt', Number(replace.state) === 1 ? 'on' : '');
  if (common.text.trim()) writeFile(dir + '/style.txt', common.text);
  mine.forEach(function (s) { writeFile(dir + '/styles/' + s.id + '.txt', s.text.trim() || common.text); });
  writeFile(dir + '/styles.tsv', mine.map(function (s) { return s.id + '\t' + s.name; }).join('\n'));
  writeFile(dir + '/provider.txt', list[index].id);
  return code === CONNECT ? 'Connect' : 'Saved';
}

function run(argv) {
  loadShared();
  if (argv[0] === 'test') {
    if (STYLES.length < 2 || LANGUAGES.length < 2 || !readFile(env('WORDUP_APP') + '/shared/note.txt')) throw new Error('Files are missing');
    return 'ok';
  }
  start();
  if (argv[0] === 'settings') {
    return showSettings(argv[1], argv.slice(2).map(function (s) {
      const p = s.split('|');
      return { id: p[0], name: p[1], installed: p[2] === '1' };
    }));
  }
  if (argv[0] === 'message') return showMessage(argv[1], argv[2]);
  if (argv[0] === 'busy') return showBusy(argv[1]);
  if (argv[0] === 'edit') return showEdit(argv[1], argv[2]);
  if (argv[0] === 'error') return showError(argv[1], argv[2]);
  const versions = [];
  for (let i = 3; i + 2 < argv.length; i += 3) versions.push({ style: argv[i], original: argv[i + 1], text: argv[i + 2] });
  return showResult(argv[1], Number(argv[2]), versions);
}
