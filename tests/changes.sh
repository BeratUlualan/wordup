#!/bin/bash
# Checks the comparison of texts on macOS (or with Node instead) and on Linux:  bash tests/changes.sh
# tests/windows.ps1 runs the same examples on Windows.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
failed=0
if command -v node >/dev/null 2>&1 || [ "$(uname)" = Darwin ]; then
  js="$(mktemp)"
  { sed -n '/^const PUNCTUATION/,/^function showBusy/p' "$ROOT/macos/window.js" | sed '$d'; cat <<'JS'
function test(rows) {
  let wrong = '';
  rows.split('\n').filter(function (l) { return l && l[0] !== '#'; }).forEach(function (l) {
    const c = l.replace(/\\n/g, '\n').split('\t'), r = changes(c[0], c[1]);
    const got = r ? r.map(function (p) { return p[0] === ' ' ? p[1] : '[' + p[0] + p[1] + ']'; }).join('') : 'none';
    if (got !== c[2]) wrong += 'got ' + JSON.stringify(got) + ', expected ' + JSON.stringify(c[2]) + '\n';
  });
  return wrong;
}
JS
  } > "$js"
  if [ "$(uname)" = Darwin ]; then
    echo 'function run(a) { return test($.NSString.stringWithContentsOfFileEncodingError($(a[0]), 4, null).js); } ObjC.import("Foundation");' >> "$js"
    wrong="$(osascript -l JavaScript "$js" "$ROOT/tests/changes.tsv")"
  else
    echo 'console.log(test(require("fs").readFileSync(process.argv[2], "utf8")))' >> "$js"
    wrong="$(node "$js" "$ROOT/tests/changes.tsv")"
  fi
  rm -f "$js"
  if [ -z "$wrong" ]; then echo "ok    changes in macos/window.js"; else echo "::error::window.js: $wrong"; failed=1; fi
fi
if command -v python3 >/dev/null 2>&1; then
  wrong="$(PYTHONDONTWRITEBYTECODE=1 PYTHONIOENCODING=utf-8 python3 - "$ROOT" <<'PY'
import sys
sys.path.insert(0, sys.argv[1] + "/linux")
from changes import changes
for line in open(sys.argv[1] + "/tests/changes.tsv", encoding="utf-8"):
    if line[0] != "#":
        old, new, expected = line.rstrip("\n").replace("\\n", "\n").split("\t")
        r = changes(old, new)
        got = "none" if r is None else "".join(t if k == " " else "[%s%s]" % (k, t) for k, t in r)
        if got != expected:
            print("got %r, expected %r" % (got, expected))
PY
)" || wrong="$wrong (python failed)"
  if [ -z "$wrong" ]; then echo "ok    changes in linux/changes.py"; else echo "::error::changes.py: $wrong"; failed=1; fi
fi
exit $failed
