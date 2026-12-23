using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading;

namespace WordUp
{
    /// <summary>One rewrite, with the style and the text it came from.</summary>
    class Version
    {
        public string Style, Original, Text;
    }

    static class Rewriter
    {
        /// <summary>Builds the prompt from the text files in shared/, as unix/lib/styles.sh does.</summary>
        public static string Prompt(string text, string style, IEnumerable<Version> earlier)
        {
            var b = new StringBuilder();
            bool own = style.StartsWith("my-");
            if (own) b.AppendLine(Settings.MyStyle(style));
            else if (style != "grammar" && style != "prompt") b.AppendLine(Settings.HowToRewrite);
            if (style != "normal" && !own) b.AppendLine(Shared.Text("styles/" + style + ".txt"));
            string language = Settings.Language;
            // Grammar only corrects, so it stays in the language of the text.
            if (language != "" && style != "grammar")
                b.AppendLine().AppendLine(Shared.Text("translate.txt").Replace("{language}", language));
            b.AppendLine().AppendLine(Shared.Text("rules.txt"));
            // Retry must differ from earlier versions in the same style. Correcting grammar has one right answer.
            var tried = earlier.Where(v => v.Style == style && v.Original == text).ToList();
            if (tried.Count > 0 && style != "grammar")
            {
                b.AppendLine().AppendLine(Shared.Text("retry.txt"));
                foreach (Version v in tried) b.AppendLine("<version>" + v.Text + "</version>");
            }
            b.AppendLine().AppendLine("<text>").AppendLine(text).AppendLine("</text>");
            return b.ToString().Replace("\r", "");
        }

        public static string Rewrite(string text, string style, IEnumerable<Version> earlier, CancellationToken cancel)
        {
            if (text.Trim() == "") throw new System.Exception("There was no text to rewrite.");
            return WithEdgesOf(text, Tools.Ask(Prompt(text, style, earlier), cancel));
        }

        /// <summary>Spaces and line breaks around the text belong to the document it came from, so the result gets the same ones.</summary>
        public static string WithEdgesOf(string original, string result)
        {
            string start = original.Substring(0, original.Length - original.TrimStart().Length);
            return start + result.Trim() + original.Substring(original.TrimEnd().Length);
        }
    }
}
