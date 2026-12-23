"""Which words changed between the original and the rewrite. macos/window.js and windows/src/Changes.cs
do the same, and tests/changes.tsv holds examples that all three must pass."""
import re

PUNCTUATION = r"!-/:-@\[-`{-~\u2018\u2019\u201c\u201d\u00ab\u00bb\u2026\u2013\u2014\u3001\u3002\uff01\uff0c\uff1f"
CJK = r"\u3040-\u30ff\u3400-\u9fff\uf900-\ufaff"
WORD = r"[^\s%s%s]+" % (PUNCTUATION, CJK)
# A word (with - ' . _ / @ : inside it), one Chinese or Japanese character, or one sign. Then the space after it.
UNIT = re.compile(r"((?:%s(?:['\u2019._@/:-]+%s)*|\S))(\s*)" % (WORD, WORD))
LIMIT = 4000000


def changes(old, new):
    """[(" ", kept), ("-", removed), ("+", added), ...], or None if comparing says nothing useful."""
    a, b = UNIT.findall(old), UNIT.findall(new)
    n, m = len(a), len(b)
    if n * m > LIMIT:
        return None
    best = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n - 1, -1, -1):
        row, below = best[i], best[i + 1]
        for j in range(m - 1, -1, -1):
            row[j] = below[j + 1] + 1 if a[i][0] == b[j][0] else max(below[j], row[j + 1])
    if best[0][0] * 5 < m:            # nearly all of it is new, as in a translation
        return None
    parts, removed, added = [], "", ""
    i = j = 0
    gap = False                       # was there a space before what was removed?
    start = re.match(r"\s*", new).group()
    if start:
        parts.append((" ", start))

    def flush():
        nonlocal removed, added
        if removed:
            removed = re.sub(r"\s+", " ", removed)
            if added and not removed.endswith(" "):
                removed += " "
            if gap and parts and not parts[-1][1][-1].isspace():
                removed = " " + removed
            parts.append(("-", removed))
        if added:
            parts.append(("+", added))
        removed = added = ""

    while i < n or j < m:
        if i < n and j < m and a[i][0] == b[j][0]:
            flush()
            if parts and parts[-1][0] == " ":
                parts[-1] = (" ", parts[-1][1] + "".join(b[j]))
            else:
                parts.append((" ", "".join(b[j])))
            i, j = i + 1, j + 1
        elif j == m or (i < n and best[i + 1][j] >= best[i][j + 1]):
            if not removed:
                gap = i > 0 and a[i - 1][1] != ""
            removed += "".join(a[i])
            i += 1
        else:
            added += "".join(b[j])
            j += 1
    flush()
    return parts
