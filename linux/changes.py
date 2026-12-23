"""Which words changed between the original and the rewrite. macos/window.js and windows/src/Changes.cs
do the same, and tests/changes.tsv holds examples that all three must pass."""
import re

PUNCTUATION = r"!-/:-@\[-`{-~\u2018\u2019\u201c\u201d\u00ab\u00bb\u2026\u2013\u2014\u3001\u3002\uff01\uff0c\uff1f"
CJK = r"\u3040-\u30ff\u3400-\u9fff\uf900-\ufaff"
WORD = r"[^\s%s%s]+" % (PUNCTUATION, CJK)
# A word (with - ' . _ / @ : inside it), one Chinese or Japanese character, or one sign. Then the space after it.
UNIT = re.compile(r"((?:%s(?:['\u2019._@/:-]+%s)*|\S))(\s*)" % (WORD, WORD))
END = "[.!?\u2026\u3002\uff01\uff1f]"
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
    # What happened to each word: (kind, old word, new word)
    steps = []
    i = j = 0
    while i < n or j < m:
        if i < n and j < m and a[i][0] == b[j][0]:
            steps.append((" ", a[i], b[j]))
            i, j = i + 1, j + 1
        elif j == m or (i < n and best[i + 1][j] >= best[i][j + 1]):
            steps.append(("-", a[i], None))
            i += 1
        else:
            steps.append(("+", None, b[j]))
            j += 1

    parts, removed, added = [], "", ""
    gap = before = False              # was there a space before what was removed?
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

    for sentence in sentences(steps):
        for kind, x, y in sentence:
            if kind == " ":
                flush()
                if parts and parts[-1][0] == " ":
                    parts[-1] = (" ", parts[-1][1] + "".join(y))
                else:
                    parts.append((" ", "".join(y)))
            elif kind == "-":
                if not removed:
                    gap = before
                removed += "".join(x)
            else:
                added += "".join(y)
            if x:
                before = x[1] != ""
        flush()
    return parts


def sentences(steps):
    """The steps, sentence by sentence. One that was mostly rewritten is shown whole, the old one and then
    the new one, because single words in many colors are hard to read."""
    found, sentence = [], []
    for k, step in enumerate(steps):
        sentence.append(step)
        if k == len(steps) - 1 or (step[0] == " " and re.fullmatch(END, step[1][0])):
            old, new = [s for s in sentence if s[1]], [s for s in sentence if s[2]]
            kept = sum(1 for s in sentence if s[0] == " ")
            runs = sum(1 for i, s in enumerate(sentence) if s[0] != " " and (i == 0 or sentence[i - 1][0] == " "))
            if runs >= 3 and kept * 2 < max(len(old), len(new)):
                sentence = [("-", s[1], None) for s in old] + [("+", None, s[2]) for s in new]
            found.append(sentence)
            sentence = []
    return found
