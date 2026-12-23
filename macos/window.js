// osascript -l JavaScript window.js busy <message>                       -> Close if cancelled
// osascript -l JavaScript window.js error <AI name> <text>               -> Retry, Connect, Settings or Close
// osascript -l JavaScript window.js result <AI name> <n> <style> <original> <text>...  -> a word and the version on screen,
//     such as "Copy 2". The word is Copy, Retry, Edit, Settings, Close or a style.
// osascript -l JavaScript window.js edit <file> <text>                  -> Saved (in the file) or Close
// osascript -l JavaScript window.js settings <folder> <id|name|installed>...   -> Saved, Connect or Close
ObjC.import('Cocoa');

let app, handler;
const actions = {};       // tag -> what to do without closing the window
const CLOSE = 1, RETRY = 2, COPY = 3, SETTINGS = 4, CONNECT = 5, PREVIOUS = 6, NEXT = 7, EDIT = 8, PICK = 9;
const WIDTHS = [68, 70, 68, 80, 78, 86];     // of the style buttons
let STYLES = [], LANGUAGES = [], SAME = '';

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
  const win = $.NSPanel.alloc.initWithContentRectStyleMaskBackingDefer($.NSMakeRect(0, 0, w, h), 1 | 2, 2, false);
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
function writeFile(path, text) {
  if (!$(text.trim() + '\n').writeToFileAtomicallyEncodingError($(path), true, 4, null)) throw new Error('Could not write ' + path);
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
  writeFile(file, view.string.js);
  return 'Saved';
}

function showResult(name, at, versions) {
  const w = 520;
  const th = Math.max.apply(null, versions.map(function (v) { return textHeight(v.text); })), h = th + 146;
  const win = makeWindow('WordUp', w, h);
  addTop(win, name, w, h);

  const old = addLabel(win, '', 18, h - 50, w - 68, 16);
  old.cell.setLineBreakMode(4);                  // cut long text with ...
  addIcon(win, 'pencil.pdf', '\u270E\uFE0E', EDIT, w - 42, h - 54, 24, 22, 'e', 'Edit the original text').setBordered(false);
  const view = addText(win, versions[at - 1].text, 15, 92, w - 30, th, false);

  let x = 20;
  const buttons = STYLES.map(function (s, i) {
    const b = addButton(win, s.name, s.tag, x, 54, s.w, 26, '');
    b.setButtonType(1);                          // stays pressed for the style on screen
    b.setControlSize(1);
    b.setFont($.NSFont.systemFontOfSize(11));
    x += s.w + 6;
    return withKey(b, String(i + 1), s.tip);
  });

  addEscape(win);
  withKey(addButton(win, 'Retry', RETRY, w - 208, 14, 90, 30, ''), 'r', 'Same style, different wording');
  addButton(win, 'Copy', COPY, w - 110, 14, 90, 30, '\r').setToolTip($('Copy and close  (Return)'));

  let previous, next, count;
  if (versions.length > 1) {
    previous = addIcon(win, 'chevron.left', '\u25C0\uFE0E', PREVIOUS, 20, 14, 40, 30, '[', 'Earlier version');
    // A plain button, because buttons center their text on every Mac.
    count = addButton(win, '', 0, 62, 17, 64, 24, '');
    count.setBordered(false);
    count.setEnabled(false);
    count.setFont($.NSFont.systemFontOfSize(11));
    next = addIcon(win, 'chevron.right', '\u25B6\uFE0E', NEXT, 128, 14, 40, 30, ']', 'Later version');
  }
  function draw() {
    const v = versions[at - 1];
    STYLES.forEach(function (s, i) { buttons[i].setState(s.id === v.style ? 1 : 0); });
    view.setString($(v.text));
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
  draw();

  const code = show(win), style = STYLES.find(function (s) { return s.tag === code; });
  return (style ? style.id : { 2: 'Retry', 3: 'Copy', 4: 'Settings', 8: 'Edit' }[code] || 'Close') + ' ' + at;
}

function showSettings(dir, list) {
  const w = 480, h = 506, win = makeWindow('WordUp settings', w, h);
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
  STYLES.forEach(function (s) { first.addItemWithTitle($(s.name)); });
  const firstId = readFile(dir + '/first-style.txt');
  first.selectItemAtIndex(Math.max(0, STYLES.findIndex(function (s) { return s.id === firstId; })));
  win.contentView.addSubview(first);
  addLabel(win, 'Write in (pick a language, or type one). Grammar never translates.', 18, h - 242, 440, 16);
  const language = addCombo(win, 18, h - 269, w - 34, 26);
  fillCombo(language, LANGUAGES, readFile(dir + '/language.txt') || SAME);
  addLabel(win, 'How to rewrite (not used by Grammar and AI prompt)', 18, h - 296, 440, 16);
  const style = addText(win, readFile(dir + '/style.txt'), 18, 76, w - 36, h - 376, true);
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
  Object.keys(models).forEach(function (id) { writeFile(dir + '/models/' + id + '.txt', models[id]); });
  const lang = language.stringValue.js.replace(/\s+/g, ' ').trim();
  writeFile(dir + '/language.txt', lang === SAME ? '' : lang);
  writeFile(dir + '/first-style.txt', STYLES[Number(first.indexOfSelectedItem)].id);
  writeFile(dir + '/custom.txt', custom.stringValue.js);
  if (style.string.js.trim()) writeFile(dir + '/style.txt', style.string.js);
  writeFile(dir + '/provider.txt', list[index].id);
  return code === CONNECT ? 'Connect' : 'Saved';
}

function run(argv) {
  loadShared();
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
