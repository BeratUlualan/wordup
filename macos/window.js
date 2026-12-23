// osascript -l JavaScript window.js busy <message>                       -> Close if cancelled
// osascript -l JavaScript window.js error <AI name> <text>               -> Retry, Connect, Settings or Close
// osascript -l JavaScript window.js result <AI name> <n> <style> <original> <text>...  -> a word and the version on screen,
//     such as "Copy 2". The word is Copy, Retry, Edit, Settings, Close or a style.
// osascript -l JavaScript window.js edit <file> <text>                  -> Saved (in the file) or Close
// osascript -l JavaScript window.js test                                 -> ok, without drawing anything
// osascript -l JavaScript window.js settings <folder> <id|name|installed>...   -> Saved, Connect or Close
ObjC.import('Cocoa');

let app, handler;
const actions = {};       // tag -> what to do without closing the window
const CLOSE = 1, RETRY = 2, COPY = 3, SETTINGS = 4, CONNECT = 5, PREVIOUS = 6, NEXT = 7, EDIT = 8, PICK = 9,
  CHANGES = 10, NOTE = 11, PICK_STYLE = 12, REMOVE_STYLE = 13;
const WIDTHS = [68, 70, 68, 80, 78, 86];     // of the style buttons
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
      }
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

function makeWindow(title, w, h) {
  // The background goes on behind the title bar, so the window is higher by that much.
  const bar = $.NSWindow.frameRectForContentRectStyleMask($.NSMakeRect(0, 0, w, h), 1 | 2).size.height - h;
  const all = $.NSMakeRect(0, 0, w, h + bar);
  const win = $.NSPanel.alloc.initWithContentRectStyleMaskBackingDefer(all, 1 | 2 | (1 << 15), 2, false);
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

function show(win) {
  app.activateIgnoringOtherApps(true);
  win.makeKeyAndOrderFront($());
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

function textHeight(text) {
  // Chinese, Japanese and Korean characters are about twice as wide.
  const lines = text.split('\n').reduce(function (n, l) {
    const wide = (l.match(/[\u1100-\u11FF\u2E80-\uD7AF\uF900-\uFAFF\uFF00-\uFF60]/g) || []).length;
    return n + Math.max(1, Math.ceil((l.length + wide) / 62));
  }, 0);
  return Math.min(360, lines * 19 + 8);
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
  const parts = [], start = /^\s*/.exec(after)[0];
  let removed = '', added = '', i = 0, j = 0;
  let gap = false;                               // was there a space before what was removed?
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
  while (i < n || j < m) {
    if (i < n && j < m && a[i][1] === b[j][1]) {
      flush();
      const last = parts[parts.length - 1];
      if (last && last[0] === ' ') last[1] += b[j][0]; else parts.push([' ', b[j][0]]);
      i += 1;
      j += 1;
    } else if (j === m || (i < n && best[i + 1][j] >= best[i][j + 1])) {
      if (!removed) gap = i > 0 && a[i - 1][2] !== '';
      removed += a[i][0];
      i += 1;
    } else {
      added += b[j][0];
      j += 1;
    }
  }
  flush();
  return parts;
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
  addLabel(win, 'Change your text, then rewrite it.', 18, h - 28, w - 36, 16);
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

// The text on screen, with the changes marked or without.
function drawText(view, pieces) {
  const store = view.textStorage;
  view.setString($(pieces.map(function (p) { return p[1]; }).join('')));
  const everything = $.NSMakeRange(0, Number(store.length));
  // The names of these attributes are their values in AppKit.
  store.removeAttributeRange($('NSBackgroundColor'), everything);
  store.removeAttributeRange($('NSStrikethrough'), everything);
  store.addAttributeValueRange($('NSColor'), $.NSColor.labelColor, everything);
  store.addAttributeValueRange($('NSFont'), $.NSFont.systemFontOfSize(14), everything);
  let from = 0;
  pieces.forEach(function (p) {
    const range = $.NSMakeRange(from, p[1].length);
    from += p[1].length;
    if (p[0] === '+') store.addAttributeValueRange($('NSBackgroundColor'), $.NSColor.systemGreenColor.colorWithAlphaComponent(0.28), range);
    if (p[0] === '-') {
      store.addAttributeValueRange($('NSStrikethrough'), $(1), range);
      store.addAttributeValueRange($('NSColor'), $.NSColor.systemRedColor, range);
    }
  });
}

function showResult(name, at, versions) {
  const w = 520, own = Math.ceil(MINE.length / 4) * 32;       // the rows of your own styles
  const th = Math.max.apply(null, versions.map(function (v) { return textHeight(v.text.trim()); })), h = th + 162 + own;
  const win = makeWindow('WordUp', w, h);
  addTop(win, name, w, h);

  const old = addLabel(win, '', 18, h - 50, w - 68, 16);
  old.cell.setLineBreakMode(4);                  // cut long text with ...
  addIcon(win, 'pencil.pdf', '\u270E\uFE0E', EDIT, w - 42, h - 54, 24, 22, 'e', 'Edit the original text').setBordered(false);
  // What is above the text stays at the top when the window grows. The first view is the glass.
  for (let i = 1; i < Number(win.contentView.subviews.count); i++) win.contentView.subviews.objectAtIndex(i).setAutoresizingMask(8);
  const view = addText(win, versions[at - 1].text, 15, 108 + own, w - 30, th, false);
  view.enclosingScrollView.setAutoresizingMask(16);

  function addStyle(s, i, x, y, width) {
    const b = addButton(win, s.name, s.tag, x, y, width, 26, '');
    b.setButtonType(1);                          // stays pressed for the style on screen
    b.setControlSize(1);
    b.setFont($.NSFont.systemFontOfSize(11));
    b.cell.setLineBreakMode(4);
    if (i < 9) return withKey(b, String(i + 1), s.tip);
    b.setToolTip($(s.tip));
    return b;
  }
  let x = 20;
  const all = STYLES.concat(MINE), buttons = STYLES.map(function (s, i) {
    const b = addStyle(s, i, x, 70 + own, s.w);
    x += s.w + 6;
    return b;
  }).concat(MINE.map(function (s, i) {
    return addStyle(s, STYLES.length + i, 20 + (i % 4) * 121, 70 + own - 32 * (Math.floor(i / 4) + 1), 115);
  }));

  addEscape(win);
  const compare = withKey(addButton(win, 'Changes', CHANGES, w - 306, 30, 90, 30, ''), 'd', 'Show what changed');
  compare.setButtonType(1);
  withKey(addButton(win, 'Retry', RETRY, w - 208, 30, 90, 30, ''), 'r', 'Same style, different wording');
  addButton(win, 'Copy', COPY, w - 110, 30, 90, 30, '\r').setToolTip($('Copy and close  (Return)'));

  const about = readFile(env('WORDUP_APP') + '/shared/note.txt').split('\n');
  const note = addButton(win, about[0], NOTE, 20, 8, w - 40, 16, '');
  note.setBordered(false);
  note.setFont($.NSFont.systemFontOfSize(10));
  note.setToolTip($('Learn more'));
  try { note.setContentTintColor($.NSColor.secondaryLabelColor); } catch (e) { /* before macOS 10.14 */ }
  actions[NOTE] = function () { $.NSWorkspace.sharedWorkspace.openURL($.NSURL.URLWithString($(about[1]))); };

  let previous, next, count;
  if (versions.length > 1) {
    previous = addIcon(win, 'chevron.left', '\u25C0\uFE0E', PREVIOUS, 20, 30, 40, 30, '[', 'Earlier version');
    // A plain button, because buttons center their text on every Mac.
    count = addButton(win, '', 0, 62, 33, 64, 24, '');
    count.setBordered(false);
    count.setEnabled(false);
    count.setFont($.NSFont.systemFontOfSize(11));
    next = addIcon(win, 'chevron.right', '\u25B6\uFE0E', NEXT, 128, 30, 40, 30, ']', 'Later version');
  }

  const remembered = env('WORDUP_DIR') + '/changes.txt';
  let marked = readFile(remembered) === 'on', height = th;
  function grow(to) {
    const f = win.frame;
    win.setFrameDisplay($.NSMakeRect(f.origin.x, f.origin.y - (to - height), f.size.width, f.size.height + to - height), true);
    height = to;
  }
  function draw() {
    // Spaces and line breaks around the text are copied, but not shown.
    const v = versions[at - 1], text = v.text.trim(), pieces = changes(v.original.trim(), text);
    all.forEach(function (s, i) { buttons[i].setState(s.id === v.style ? 1 : 0); });
    compare.setEnabled(pieces !== null);
    compare.setState(marked && pieces ? 1 : 0);
    compare.setToolTip($(pieces ? 'Show what changed  (\u2318D)' : 'Too different to compare'));
    const shown = marked && pieces ? pieces : [[' ', text]];
    grow(Math.max(th, textHeight(shown.map(function (p) { return p[1]; }).join(''))));
    drawText(view, shown);
    old.setStringValue($('Original: ' + v.original.trim().replace(/\s+/g, ' ').slice(0, 300)));
    old.setToolTip($(v.original.slice(0, 2000)));
    if (count) {
      count.setTitle($(at + ' of ' + versions.length));
      previous.setEnabled(at > 1);
      next.setEnabled(at < versions.length);
    }
  }
  actions[PREVIOUS] = function () { if (at > 1) { at -= 1; draw(); } };
  actions[NEXT] = function () { if (at < versions.length) { at += 1; draw(); } };
  actions[CHANGES] = function () {
    marked = !marked;
    try { writeFile(remembered, marked ? 'on' : ''); } catch (e) { /* only this window, then */ }
    draw();
  };
  draw();

  const code = show(win), style = all.find(function (s) { return s.tag === code; });
  return (style ? style.id : { 2: 'Retry', 3: 'Copy', 4: 'Settings', 8: 'Edit' }[code] || 'Close') + ' ' + at;
}

function showSettings(dir, list) {
  const w = 480, h = 566, win = makeWindow('WordUp settings', w, h);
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
  const style = addText(win, '', 18, 76, w - 36, h - 438, true);
  const common = { name: 'Normal, Shorter, Formal and Friendlier', text: readFile(dir + '/style.txt') };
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
  if (argv[0] === 'busy') return showBusy(argv[1]);
  if (argv[0] === 'edit') return showEdit(argv[1], argv[2]);
  if (argv[0] === 'error') return showError(argv[1], argv[2]);
  const versions = [];
  for (let i = 3; i + 2 < argv.length; i += 3) versions.push({ style: argv[i], original: argv[i + 1], text: argv[i + 2] });
  return showResult(argv[1], Number(argv[2]), versions);
}
