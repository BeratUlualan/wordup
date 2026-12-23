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

            // What happened to each word
            var steps = new List<Step>();
            for (int i = 0, j = 0; i < n || j < m;)
            {
                if (i < n && j < m && x[i] == y[j]) steps.Add(new Step { Kind = ' ', Old = a[i++], New = b[j++] });
                else if (j == m || (i < n && best[i + 1, j] >= best[i, j + 1])) steps.Add(new Step { Kind = '-', Old = a[i++] });
                else steps.Add(new Step { Kind = '+', New = b[j++] });
            }

            var parts = new List<Change>();
            string removed = "", added = "", start = Regex.Match(now, @"^\s*").Value;
            if (start != "") parts.Add(new Change { Kind = ' ', Text = start });
            bool gap = false, space = false;         // was there a space before what was removed?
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
            foreach (List<Step> sentence in Sentences(steps))
            {
                foreach (Step s in sentence)
                {
                    if (s.Kind == ' ')
                    {
                        flush();
                        if (parts.Count > 0 && parts[parts.Count - 1].Kind == ' ') parts[parts.Count - 1].Text += s.New.Value;
                        else parts.Add(new Change { Kind = ' ', Text = s.New.Value });
                    }
                    else if (s.Kind == '-')
                    {
                        if (removed == "") gap = space;
                        removed += s.Old.Value;
                    }
                    else added += s.New.Value;
                    if (s.Old != null) space = s.Old.Groups[2].Length > 0;
                }
                flush();
            }
            return parts;
        }

        class Step
        {
            public char Kind;
            public Match Old, New;
        }

        /// <summary>The steps, sentence by sentence. One that was mostly rewritten is shown whole, the old one and then
        /// the new one, because single words in many colors are hard to read.</summary>
        static IEnumerable<List<Step>> Sentences(List<Step> steps)
        {
            var sentence = new List<Step>();
            for (int k = 0; k < steps.Count; k++)
            {
                sentence.Add(steps[k]);
                bool end = steps[k].Kind == ' ' && Regex.IsMatch(steps[k].Old.Groups[1].Value, @"^[.!?\u2026\u3002\uff01\uff1f]$");
                if (k < steps.Count - 1 && !end) continue;
                List<Step> old = sentence.Where(s => s.Old != null).ToList(), now = sentence.Where(s => s.New != null).ToList();
                int kept = sentence.Count(s => s.Kind == ' ');
                int runs = sentence.Where((s, i) => s.Kind != ' ' && (i == 0 || sentence[i - 1].Kind == ' ')).Count();
                if (runs >= 3 && kept * 2 < Math.Max(old.Count, now.Count))
                    sentence = old.Select(s => new Step { Kind = '-', Old = s.Old }).Concat(now.Select(s => new Step { Kind = '+', New = s.New })).ToList();
                yield return sentence;
                sentence = new List<Step>();
            }
        }
    }
}
