using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace WordUp
{
    /// <summary>A piece of text that was kept (' '), removed ('-') or added ('+').</summary>
    class Change
    {
        public char Kind;
        public string Text;
    }

    /// <summary>Which words changed between the original and the rewrite. macos/window.js and linux/changes.py
    /// do the same, and tests/changes.tsv holds examples that all three must pass.</summary>
    static class Changes
    {
        const string Punctuation = @"!-/:-@\[-`{-~\u2018\u2019\u201c\u201d\u00ab\u00bb\u2026\u2013\u2014\u3001\u3002\uff01\uff0c\uff1f";
        const string Cjk = @"\u3040-\u30ff\u3400-\u9fff\uf900-\ufaff";
        const string Word = @"[^\s" + Punctuation + Cjk + "]+";
        // A word (with - ' . _ / @ : inside it), one Chinese or Japanese character, or one sign. Then the space after it.
        static readonly Regex Unit = new Regex("(" + Word + @"(?:['\u2019._@/:-]+" + Word + @")*|\S)(\s*)");
        const long Limit = 4000000;

        public static int Words(string text)
        {
            return Unit.Matches(text).Cast<Match>().Count(u => !Regex.IsMatch(u.Groups[1].Value, "^[" + Punctuation + "]+$"));
        }

        /// <summary>The pieces in order, or null if comparing says nothing useful.</summary>
        public static List<Change> Between(string old, string now)
        {
            Match[] a = Unit.Matches(old).Cast<Match>().ToArray(), b = Unit.Matches(now).Cast<Match>().ToArray();
            string[] x = a.Select(u => u.Groups[1].Value).ToArray(), y = b.Select(u => u.Groups[1].Value).ToArray();
            int n = a.Length, m = b.Length;
            if ((long)n * m > Limit) return null;
            var best = new int[n + 1, m + 1];
            for (int p = n - 1; p >= 0; p--)
                for (int q = m - 1; q >= 0; q--)
                    best[p, q] = x[p] == y[q] ? best[p + 1, q + 1] + 1 : Math.Max(best[p + 1, q], best[p, q + 1]);
            if (best[0, 0] * 5 < m) return null;     // nearly all of it is new, as in a translation

            var parts = new List<Change>();
            string removed = "", added = "", start = Regex.Match(now, @"^\s*").Value;
            if (start != "") parts.Add(new Change { Kind = ' ', Text = start });
            bool gap = false;                        // was there a space before what was removed?
            Action flush = () =>
            {
                if (removed != "")
                {
                    removed = Regex.Replace(removed, @"\s+", " ");
                    if (added != "" && !removed.EndsWith(" ")) removed += " ";
                    if (gap && parts.Count > 0 && !char.IsWhiteSpace(parts[parts.Count - 1].Text.Last())) removed = " " + removed;
                    parts.Add(new Change { Kind = '-', Text = removed });
                }
                if (added != "") parts.Add(new Change { Kind = '+', Text = added });
                removed = added = "";
            };
            int i = 0, j = 0;
            while (i < n || j < m)
            {
                if (i < n && j < m && x[i] == y[j])
                {
                    flush();
                    if (parts.Count > 0 && parts[parts.Count - 1].Kind == ' ') parts[parts.Count - 1].Text += b[j].Value;
                    else parts.Add(new Change { Kind = ' ', Text = b[j].Value });
                    i++;
                    j++;
                }
                else if (j == m || (i < n && best[i + 1, j] >= best[i, j + 1]))
                {
                    if (removed == "") gap = i > 0 && a[i - 1].Groups[2].Length > 0;
                    removed += a[i++].Value;
                }
                else added += b[j++].Value;
            }
            flush();
            return parts;
        }
    }
}
