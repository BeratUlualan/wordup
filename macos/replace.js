// "WordUp Replace", a small helper app that puts the rewrite in the place of the selected text. It is an app of its own
// so that only it needs the Accessibility permission, which lets it press Cmd+C and Cmd+V in another app.
//   open -W -n -g "WordUp Replace.app" --args <folder>
// The folder holds: target (process id and bundle id of the app), selected (the text it had) and new (the rewrite).
// The answer is written to <folder>/result:
//   replaced    done
//   permission  not allowed yet, and macOS has asked
//   gone        the app was closed or didn't come to the front
//   changed     something else is selected now, so nothing was touched
//   allowed     only with an empty folder: the permission is there
//   error ...   anything else
// The rewrite is on the clipboard in every case, so nothing is lost.
ObjC.import('Cocoa');
ObjC.import('ApplicationServices');
ObjC.bindFunction('AXIsProcessTrustedWithOptions', ['bool', ['id']]);
const COMMAND = 1 << 20;

function read(path) {
  const s = $.NSString.stringWithContentsOfFileEncodingError($(path), 4, null);
  return s.isNil() ? '' : s.js;
}
function write(path, text) { $(text).writeToFileAtomicallyEncodingError($(path), true, 4, null); }

// Waits in the run loop, because macOS tells an app only there which app is in front.
function wait(seconds) { $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(seconds)); delay(0.01); }
function until(seconds, done) {
  for (let i = 0; i < seconds * 20; i++) {
    if (done()) return true;
    wait(0.05);
  }
  return done();
}

// The key that types this letter with Command, whatever the keyboard layout.
function keyFor(letter, usual) {
  for (let code = 0; code < 51; code++) {
    const e = $.CGEventCreateKeyboardEvent($(), code, true);
    $.CGEventSetFlags(e, COMMAND);
    const typed = $.NSEvent.eventWithCGEvent(e).characters;
    if (!typed.isNil() && typed.js.toLowerCase() === letter) return code;
  }
  return usual;
}
function press(code) {
  [true, false].forEach(function (down) {
    const e = $.CGEventCreateKeyboardEvent($(), code, down);
    $.CGEventSetFlags(e, COMMAND);
    $.CGEventPost(0, e);
    wait(0.03);
  });
}

// The same words can come with other line breaks or spaces, depending on how an app hands them over.
function same(a, b) {
  function plain(t) { return t.replace(/\r\n?|\u2028|\u2029/g, '\n').replace(/\u00a0/g, ' ').trim(); }
  return plain(a) !== '' && plain(a) === plain(b);
}

function replace(folder) {
  const allowed = $.AXIsProcessTrustedWithOptions($({ AXTrustedCheckOptionPrompt: true }));
  const text = read(folder + '/new'), board = $.NSPasteboard.generalPasteboard;
  if (!text) return allowed ? 'allowed' : 'permission';
  function toClipboard(t) {
    board.clearContents;
    board.setStringForType($(t), $('public.utf8-plain-text'));
  }
  toClipboard(text);
  if (!allowed) return 'permission';

  const target = read(folder + '/target').split('\n'), pid = Number(target[0]);
  const app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(pid);
  if (!pid || app.isNil() || app.terminated || app.bundleIdentifier.js !== target[1]) return 'gone';
  function inFront() { return Number($.NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier) === pid; }
  app.activateWithOptions(2);
  if (!until(2, inFront)) return 'gone';
  // Keys that are still held down would join in.
  until(1, function () { return (Number($.NSEvent.modifierFlags) & 0x1e0000) === 0; });
  wait(0.15);

  // Is the same text still selected? Copying it is the one way that works in every app.
  const before = Number(board.changeCount);
  press(keyFor('c', 8));
  if (!until(1, function () { return Number(board.changeCount) !== before; })) return 'changed';
  wait(0.1);
  const copied = board.stringForType($('public.utf8-plain-text')), now = copied.isNil() ? '' : copied.js;
  const matches = same(now, read(folder + '/selected'));
  // A selected line ends with a line break, which the rewrite may lack.
  toClipboard(matches && /\n$/.test(now) && !/\n$/.test(text) ? text + '\n' : text);
  if (!matches) return 'changed';
  if (!inFront()) return 'gone';
  press(keyFor('v', 9));
  wait(0.3);
  return 'replaced';
}

function run() {
  const args = ObjC.deepUnwrap($.NSProcessInfo.processInfo.arguments), folder = args[args.length - 1];
  if (args.length < 2 || folder[0] !== '/') return;           // opened by hand
  let result;
  try { result = replace(folder); } catch (e) { result = 'error ' + e; }
  write(folder + '/result', result + '\n');
}
