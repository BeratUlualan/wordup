using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace WordUp
{
    /// <summary>The popup: shows a rewrite and offers styles, retries and earlier versions.</summary>
    class PopupForm : Form
    {
        const int TextWidth = 500;
        readonly ToolTip tips = new ToolTip();
        readonly List<Version> versions = new List<Version>();
        readonly Dictionary<string, Button> styles = new Dictionary<string, Button>();
        readonly Label name = Ui.Small(""), original = Ui.Small(""), count = Ui.Small("");
        readonly RichTextBox text = new RichTextBox
        {
            ReadOnly = true, BorderStyle = BorderStyle.None, Width = TextWidth, BackColor = SystemColors.Window,
            DetectUrls = false, TabStop = false, ScrollBars = RichTextBoxScrollBars.None
        };
        readonly Button pencil, previous, next, compare, retry, copy, signIn, cancel;
        readonly Control navigation;
        readonly TableLayoutPanel styleRows = Ui.Table(1);
        List<Style> all;
        Font crossed;
        bool marked = Settings.Get("changes.txt") == "on";
        CancellationTokenSource work;
        string input, style;
        bool failed;
        int at;                           // the version on screen, from 0

        public PopupForm(string text) : this()
        {
            input = text;
            style = Settings.FirstStyle;
            Shown += (s, e) => { Activate(); Start(); };
        }

        PopupForm()
        {
            Ui.Setup(this, "WordUp");
            TopMost = true;
            text.Font = new Font(Font.FontFamily, Font.Size * 1.2f);
            crossed = new Font(text.Font, FontStyle.Strikeout);
            original.AutoSize = false;
            original.AutoEllipsis = true;
            original.Size = new Size(TextWidth - 40, Font.Height + 4);

            pencil = Ui.Drawing("pencil-symbolic.svg", Edit, tips, "Edit the original text  (Ctrl+E)");
            previous = Ui.Icon("\uE76B", "<", () => Move(-1), tips, "Earlier version  (Ctrl+[)");
            next = Ui.Icon("\uE76C", ">", () => Move(1), tips, "Later version  (Ctrl+])");
            compare = Ui.Button("Changes", Mark, tips);
            retry = Ui.Button("Retry", Retry, tips, "Same style, different wording  (Ctrl+R)");
            copy = Ui.Button("Copy", Copy, tips, "Copy and close  (Enter)");
            Ui.Highlight(copy, true);
            signIn = Ui.Button("Sign in", () => Connect.Open());
            cancel = Ui.Button("Cancel", CancelWork);
            Button gear = Ui.Icon("\uE713", "...", OpenSettings, tips, "Settings  (Ctrl+,)");

            ShowStyles();
            navigation = Ui.Row(previous, count, next);

            TableLayoutPanel t = Ui.Table(1);
            t.Controls.Add(Ui.Sides(name, gear));
            t.Controls.Add(Ui.Sides(original, pencil));
            t.Controls.Add(text);
            t.Controls.Add(styleRows);
            t.Controls.Add(Ui.Sides(navigation, Ui.Row(signIn, compare, retry, copy, cancel)));
            t.Controls.Add(Ui.Link(Shared.Note[0], Shared.Note[1]));
            Controls.Add(t);
            FormClosed += (s, e) => CancelWork();
        }

        // One row for the styles that come with WordUp, then four of your own in each row.
        void ShowStyles()
        {
            all = Settings.Styles;
            styles.Clear();
            while (styleRows.Controls.Count > 0) styleRows.Controls[0].Dispose();
            FlowLayoutPanel row = null;
            for (int i = 0; i < all.Count; i++)
            {
                Style s = all[i];
                int own = i - Shared.Styles.Count;
                if (i == 0 || (own >= 0 && own % 4 == 0)) styleRows.Controls.Add(row = Ui.Row());
                Button b = Ui.Button(s.Name, () => Use(s.Id), tips, s.Tip + (i < 9 ? "  (Ctrl+" + (i + 1) + ")" : ""));
                b.UseMnemonic = false;
                b.MinimumSize = new Size(72, 28);
                if (own >= 0)
                {
                    b.AutoSize = false;
                    b.AutoEllipsis = true;
                    b.Size = new Size(TextWidth / 4 - 6, 28);
                }
                styles[s.Id] = b;
                row.Controls.Add(b);
            }
        }

        bool Busy { get { return work != null; } }
        Version Current { get { return versions[at]; } }

        // ---- Rewriting

        void Start()
        {
            var token = work = new CancellationTokenSource();
            string from = input, how = style;
            Version[] earlier = versions.ToArray();
            failed = false;
            Draw("Rewriting...");
            ThreadPool.QueueUserWorkItem(_ =>
            {
                string answer = null, error = null;
                try { answer = Rewriter.Rewrite(from, how, earlier, token.Token); }
                catch (OperationCanceledException) { return; }
                catch (Exception e) { error = e.Message; }
                try { BeginInvoke((Action)(() => Finish(token, from, how, answer, error))); }
                catch (InvalidOperationException) { }   // the window was closed meanwhile
            });
        }

        void Finish(CancellationTokenSource token, string from, string how, string answer, string error)
        {
            if (work != token) return;
            work = null;
            failed = error != null;
            if (!failed)
            {
                versions.Add(new Version { Style = how, Original = from, Text = answer });
                at = versions.Count - 1;
            }
            Draw(error);
            if (!failed) copy.Focus();
        }

        void CancelWork()
        {
            if (!Busy) return;
            work.Cancel();
            work = null;
            if (IsDisposed || Disposing) return;
            if (versions.Count == 0) Close(); else Draw(null);
        }

        // ---- Buttons. Every version remembers the text it came from, so work on from the one on screen.

        void Use(string id)
        {
            if (Busy || versions.Count == 0) return;
            input = Current.Original;
            style = id;
            Start();
        }

        void Retry()
        {
            if (Busy) return;
            if (failed) Start(); else Use(Current.Style);
        }

        void Copy()
        {
            if (Busy || versions.Count == 0) return;
            Clip.Write(Current.Text);
            Close();
        }

        void Edit()
        {
            if (Busy || versions.Count == 0) return;
            using (var form = new EditForm(Current.Original))
            {
                if (form.ShowDialog(this) != DialogResult.OK) return;
                style = Current.Style;
                input = form.Value;
                Start();
            }
        }

        void OpenSettings()
        {
            if (Busy) return;
            using (var form = new SettingsForm())
            {
                bool saved = form.ShowDialog(this) == DialogResult.OK;
                ShowStyles();
                if (!styles.ContainsKey(style)) style = "normal";     // it was removed
                if (saved && failed) Start(); else Draw(failed ? text.Text : null);
            }
        }

        void Mark()
        {
            if (Busy || failed || versions.Count == 0 || !compare.Enabled) return;
            marked = !marked;
            Settings.Set("changes.txt", marked ? "on" : "");
            Draw(null);
        }

        new void Move(int step)
        {
            if (Busy || versions.Count == 0) return;
            at = Math.Max(0, Math.Min(versions.Count - 1, at + step));
            failed = false;
            Draw(null);
        }

        // ---- Drawing

        void Draw(string message)
        {
            bool result = message == null && versions.Count > 0;
            string model = Settings.Model(Settings.Provider.Id), language = Settings.Language;
            name.Text = Settings.Provider.Name + (model == "" ? "" : " (" + model + ")") + (language == "" ? "" : "  -  " + language);
            string source = result ? Current.Original : input;
            original.Text = "Original: " + Regex.Replace(source.Trim(), @"\s+", " ");
            tips.SetToolTip(original, source.Length > 2000 ? source.Substring(0, 2000) : source);
            List<Change> changes = result ? Changes.Between(Current.Original.Replace("\r", "").Trim(), Current.Text.Replace("\r", "").Trim()) : null;
            bool mark = marked && changes != null;
            ShowText(mark ? changes : new List<Change> { new Change { Kind = ' ', Text = (result ? Current.Text : message ?? "").Replace("\r", "").Trim() } });

            foreach (var pair in styles)
            {
                pair.Value.Enabled = !Busy;
                Ui.Highlight(pair.Value, pair.Key == (result ? Current.Style : style));
            }
            count.Text = (at + 1) + " of " + versions.Count;
            navigation.Visible = !Busy && versions.Count > 1;
            previous.Enabled = at > 0;
            next.Enabled = at < versions.Count - 1;
            styleRows.Visible = versions.Count > 0 || Busy;
            compare.Visible = result;
            compare.Enabled = changes != null;
            Ui.Highlight(compare, mark);
            tips.SetToolTip(compare, changes != null ? "Show what changed  (Ctrl+D)" : "Too different to compare");
            pencil.Visible = result;
            copy.Visible = result;
            retry.Visible = !Busy;
            signIn.Visible = failed && !Busy;
            cancel.Visible = Busy;
        }

        // The text, with what was added in green and what was removed crossed out.
        void ShowText(List<Change> pieces)
        {
            string shown = string.Concat(pieces.Select(p => p.Text));
            text.Clear();
            text.Text = shown;
            int from = 0;
            foreach (Change p in pieces)
            {
                text.Select(from, p.Text.Length);
                from += p.Text.Length;
                if (p.Kind == '+')
                {
                    text.SelectionBackColor = Color.FromArgb(190, 236, 200);
                    text.SelectionColor = Color.Black;
                }
                else if (p.Kind == '-')
                {
                    text.SelectionColor = Color.FromArgb(200, 50, 45);
                    text.SelectionFont = crossed;
                }
            }
            Size size = TextRenderer.MeasureText(shown + " ", text.Font, new Size(TextWidth - 12, 0), TextFormatFlags.WordBreak | TextFormatFlags.TextBoxControl | TextFormatFlags.NoPrefix);
            text.ScrollBars = size.Height > 354 ? RichTextBoxScrollBars.Vertical : RichTextBoxScrollBars.None;
            text.Height = Math.Min(360, size.Height + 6);
            text.Select(0, 0);
        }

        protected override bool ProcessCmdKey(ref Message m, Keys key)
        {
            switch (key)
            {
                case Keys.Escape: Close(); return true;
                case Keys.Enter: if (failed) Retry(); else Copy(); return true;
                case Keys.Control | Keys.R: Retry(); return true;
                case Keys.Control | Keys.E: Edit(); return true;
                case Keys.Control | Keys.D: Mark(); return true;
                case Keys.Control | Keys.Oemcomma: OpenSettings(); return true;
                case Keys.Control | Keys.OemOpenBrackets: Move(-1); return true;
                case Keys.Control | Keys.OemCloseBrackets: Move(1); return true;
            }
            int digit = (int)(key & ~Keys.Control) - (int)Keys.D1;
            if ((key & Keys.Control) != 0 && digit >= 0 && digit < Math.Min(9, all.Count)) { Use(all[digit].Id); return true; }
            return base.ProcessCmdKey(ref m, key);
        }
    }

    /// <summary>Changes the original text before it is rewritten again.</summary>
    class EditForm : Form
    {
        readonly TextBox box = new TextBox { Multiline = true, AcceptsReturn = true, ScrollBars = ScrollBars.Vertical, Size = new Size(500, 130) };
        public string Value { get { return box.Text.Replace("\r", ""); } }

        public EditForm(string text)
        {
            Ui.Setup(this, "Edit original text");
            TopMost = true;
            StartPosition = FormStartPosition.CenterParent;
            box.Text = text.Replace("\r", "").Replace("\n", "\r\n");
            box.Select(box.TextLength, 0);
            Button ok = Ui.Button("Rewrite", Accept), cancel = Ui.Button("Cancel", Close);
            Ui.Highlight(ok, true);
            TableLayoutPanel t = Ui.Table(1);
            t.Controls.Add(Ui.Small("Change your text, then rewrite it.  (Ctrl+Enter)"));
            t.Controls.Add(box);
            t.Controls.Add(Ui.Sides(new Label { AutoSize = true }, Ui.Row(cancel, ok)));
            Controls.Add(t);
            ActiveControl = box;
        }

        void Accept()
        {
            if (Value.Trim() != "") DialogResult = DialogResult.OK;
        }

        protected override bool ProcessCmdKey(ref Message m, Keys key)
        {
            if (key == Keys.Escape) { Close(); return true; }
            if (key == (Keys.Control | Keys.Enter)) { Accept(); return true; }
            return base.ProcessCmdKey(ref m, key);
        }
    }
}
