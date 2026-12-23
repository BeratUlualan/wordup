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
        const int Least = 560;             // the narrowest it gets
        readonly ToolTip tips = new ToolTip();
        readonly List<Version> versions = new List<Version>();
        readonly Dictionary<string, Button> styles = new Dictionary<string, Button>();
        readonly Label count = Ui.Small(""), changed = Ui.Small(""), words = Ui.Small("");
        readonly ComboBox menu = Ui.Menu(200), language = Ui.Menu(150);
        readonly RichTextBox text = new RichTextBox
        {
            BorderStyle = BorderStyle.None, BackColor = SystemColors.Window, Margin = new Padding(8, 2, 8, 2),
            DetectUrls = false, TabStop = false, ScrollBars = RichTextBoxScrollBars.Vertical, Dock = DockStyle.Fill
        };
        readonly TextBox source = new TextBox
        {
            Multiline = true, ReadOnly = true, BorderStyle = BorderStyle.None, BackColor = SystemColors.Control, Dock = DockStyle.Top,
            TabStop = false, ScrollBars = ScrollBars.Vertical, Margin = new Padding(3, 3, 3, 8)
        };
        readonly Button pencil, previous, next, clean, marks, original, retry, copy, signIn, cancel;
        readonly Control navigation;
        readonly FlowLayoutPanel styleRows = new FlowLayoutPanel { AutoSize = true, Dock = DockStyle.Top, Margin = Padding.Empty };
        readonly TableLayoutPanel table = Ui.Table(1), card = Ui.Table(1);
        readonly Control origin;
        List<Provider> connected = new List<Provider>();
        List<Change> changes;
        List<Style> all;
        Font crossed;
        Button more;                      // the menu with the styles that don't fit, if there are any
        int onLine;                       // how many styles are not in that menu
        readonly Label hint = Ui.Small("Click the text to edit it");
        Size moving;                      // the size when the person started to move or resize it
        bool marked, drawing, fitting, open = Settings.Get("original.txt") == "open";
        Size sized;                       // what the person made it, or empty
        CancellationTokenSource work;
        string input, style, problem;     // problem: what is on screen instead of a rewrite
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
            AutoSize = false;
            FormBorderStyle = FormBorderStyle.Sizable;
            MinimumSize = new Size(Least, 380);
            TopMost = true;
            text.Font = new Font(Font.FontFamily, Font.Size * 1.2f);
            crossed = new Font(text.Font, FontStyle.Strikeout);
            text.TextChanged += (s, e) => Typed();

            pencil = Ui.Drawing("pencil-symbolic.svg", Edit, tips, "Change the original, and the AI writes a new version  (Ctrl+E)");
            previous = Ui.Icon("\uE76B", "<", () => Move(-1), tips, "Earlier version  (Ctrl+[)");
            next = Ui.Icon("\uE76C", ">", () => Move(1), tips, "Later version  (Ctrl+])");
            clean = Ui.Pill("Clean", () => Mark(false), tips, "The new text. Make your final changes here. The AI is not asked again.");
            marks = Ui.Pill("Changes", () => Mark(true), tips, "Show what changed  (Ctrl+D)");
            original = Ui.Pill("", Unfold, tips, "Show the original text");
            original.TextAlign = ContentAlignment.MiddleLeft;
            original.AutoEllipsis = true;
            original.AutoSize = false;
            original.Dock = DockStyle.Fill;
            original.Height = 28;
            original.BackColor = SystemColors.Window;
            retry = Ui.Button("Retry", Again, tips, "Same style, different wording  (Ctrl+R)");
            copy = Ui.Button("Copy text", Copy, tips, "Copy and close  (Enter, or Ctrl+Enter while you change the text)");
            Ui.Highlight(copy, true);
            signIn = Ui.Button("Sign in", () => Connect.Open());
            cancel = Ui.Button("Cancel", CancelWork);
            Button gear = Ui.Icon("\uE713", "...", OpenSettings, tips, "Settings  (Ctrl+,)");

            ShowStyles();
            navigation = Ui.Row(previous, count, next);
            count.Margin = new Padding(3, 8, 3, 0);
            ShowMenus();
            menu.SelectionChangeCommitted += (s, e) => PickProvider();
            language.SelectionChangeCommitted += (s, e) => PickLanguage();
            tips.SetToolTip(menu, "The AI. Another one rewrites your text again");
            tips.SetToolTip(language, "Write in this language");

            // From the top down. The row with the text takes the room that is left.
            card.BackColor = SystemColors.Window;
            card.Padding = new Padding(4);
            card.Margin = new Padding(3, 6, 3, 6);
            card.AutoSize = false;
            card.Paint += (s, e) => ControlPaint.DrawBorder(e.Graphics, card.ClientRectangle, SystemColors.ControlLight, ButtonBorderStyle.Solid);
            Label title = Ui.Small("Suggested rewrite");
            title.ForeColor = SystemColors.WindowText;
            title.Font = new Font(Font, FontStyle.Bold);
            Ui.AddRow(card, Ui.Sides(Ui.Row(title, hint), Ui.Row(clean, marks)));
            Ui.AddRow(card, text, true);
            Ui.AddRow(card, Ui.Sides(changed, words));
            Ui.AddRow(table, Ui.Sides(menu, Ui.Row(language, gear)));
            Ui.AddRow(table, Ui.Sides(Ui.Small("Writing style"), Ui.Small("Ctrl 1\u2013" + Math.Min(9, all.Count))));
            Ui.AddRow(table, styleRows);
            Ui.AddRow(table, card, true);
            card.Dock = DockStyle.Fill;
            origin = Ui.Sides(original, pencil);
            original.Anchor = AnchorStyles.Left | AnchorStyles.Right;
            Ui.AddRow(table, origin);
            Ui.AddRow(table, source);
            Ui.AddRow(table, Ui.Sides(navigation, Ui.Row(signIn, retry, copy, cancel)));
            Ui.AddRow(table, Ui.Link(Shared.Note[0], Shared.Note[1]));
            table.AutoSize = false;
            Controls.Add(table);

            string[] size = Settings.Get("size.txt").Split(' ');
            int wide, high;
            if (size.Length == 2 && int.TryParse(size[0], out wide) && int.TryParse(size[1], out high)) sized = new Size(wide, high);
            ClientSize = sized.IsEmpty ? new Size(620, 400) : sized;
            ResizeEnd += (s, e) =>
            {
                if (ClientSize == sized || fitting) return;
                if (moving != ClientSize) Settings.Set("size.txt", ClientSize.Width + " " + ClientSize.Height);
                if (moving != ClientSize) sized = ClientSize;
            };
            ResizeBegin += (s, e) => moving = ClientSize;
            FormClosed += (s, e) => CancelWork();
        }

        // Styles stay on one line. Those that don't fit are in a menu at its end.
        void ShowStyles()
        {
            all = Settings.Styles;
            styles.Clear();
            var widths = new List<int>();
            while (styleRows.Controls.Count > 0) styleRows.Controls[0].Dispose();
            for (int i = 0; i < all.Count; i++)
            {
                Style s = all[i];
                Button b = Ui.Pill(s.Name, () => Use(s.Id), tips, s.Tip + (i < 9 ? "  (Ctrl+" + (i + 1) + ")" : ""));
                styles[s.Id] = b;
                b.Font = Font;                // measured before it is in the window
                widths.Add(b.GetPreferredSize(Size.Empty).Width + b.Margin.Horizontal);
            }
            int room = (sized.IsEmpty ? 620 : sized.Width) - Padding.Horizontal - 6;
            onLine = all.Count;
            if (widths.Sum() > room) while (onLine > 1 && widths.Take(onLine).Sum() + 180 > room) onLine--;
            for (int i = 0; i < onLine; i++) styleRows.Controls.Add(styles[all[i].Id]);
            if (onLine == all.Count) { more = null; return; }
            var list = new ContextMenuStrip { ShowImageMargin = false };
            foreach (Style s in all.Skip(onLine))
            {
                Style picked = s;
                list.Items.Add(s.Name.Replace("&", "&&"), null, (o, e) => Use(picked.Id));
            }
            more = Ui.Pill("More  \u25BE", null, tips, "More styles");
            more.MaximumSize = new Size(174, 28);
            more.AutoEllipsis = true;
            Button under = more;
            more.Click += (o, e) => list.Show(under, new Point(0, under.Height));
            styleRows.Controls.Add(more);
        }

        // ---- The AI and the language. Another choice is kept for next time, and rewrites the text right away.

        void ShowMenus()
        {
            connected = Shared.Providers.Where(p => p.Id == Settings.Provider.Id ||
                (Tools.Installed(p) && (p.Id != "custom" || Settings.Get("custom.txt") != ""))).ToList();
            menu.Items.Clear();
            menu.Items.AddRange(connected.Select(p => (object)p.Name).ToArray());
            menu.SelectedIndex = connected.FindIndex(p => p.Id == Settings.Provider.Id);
            string now = Settings.Language == "" ? Shared.Languages[0] : Settings.Language;
            language.Items.Clear();
            language.Items.AddRange(Shared.Languages);
            if (!Shared.Languages.Contains(now)) language.Items.Add(now);
            language.SelectedItem = now;
            // Only as wide as the name on show. The lists open wider.
            foreach (ComboBox box in new[] { menu, language })
            {
                box.Width = Math.Min(240, TextRenderer.MeasureText(box.Text, Font).Width + 36);
                box.DropDownWidth = 240;
            }
        }

        void PickProvider()
        {
            string id = connected[menu.SelectedIndex].Id;
            if (Busy || id == Settings.Provider.Id) { ShowMenus(); return; }
            Settings.Set("provider.txt", id);
            Again();
        }

        void PickLanguage()
        {
            string picked = (string)language.SelectedItem, now = picked == Shared.Languages[0] ? "" : picked;
            if (Busy || now == Settings.Language) { ShowMenus(); return; }
            Settings.Set("language.txt", now);
            // Grammar never translates.
            if (!failed && versions.Count > 0 && Current.Style == "grammar" && now != "") Use("normal"); else Again();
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
                marked = WantsMarks();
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
            Keep();
            input = Current.Original;
            style = id;
            Start();
        }

        void Again()
        {
            if (Busy) return;
            if (failed) Start(); else Use(Current.Style);
        }

        void Copy()
        {
            if (Busy || versions.Count == 0) return;
            Keep();
            Clip.Write(Current.Text);
            Close();
        }

        void Edit()
        {
            if (Busy || versions.Count == 0) return;
            Keep();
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
            if (!failed) Keep();
            using (var form = new SettingsForm())
            {
                bool saved = form.ShowDialog(this) == DialogResult.OK;
                ShowStyles();
                ShowMenus();
                if (!styles.ContainsKey(style)) style = "normal";     // it was removed
                if (saved && failed) Start(); else Draw(failed ? problem : null);
            }
        }

        // Clean is the usual view. After Grammar, the changes are what you want to see.
        string Memory { get { return Current.Style == "grammar" ? "changes-grammar.txt" : "changes.txt"; } }
        bool WantsMarks()
        {
            string kept = Settings.Get(Memory);
            return kept == "" ? Current.Style == "grammar" : kept == "on";
        }

        void Mark(bool on)
        {
            if (Busy || failed || versions.Count == 0 || (on && changes == null)) return;
            Keep();
            marked = on;
            Settings.Set(Memory, on ? "on" : "off");
            Draw(null);
        }

        void Unfold()
        {
            if (!failed && !Busy) Keep();
            open = !open;
            Settings.Set("original.txt", open ? "open" : "");
            Draw(Busy ? "Rewriting..." : failed ? problem : null);
        }

        void Keep()
        {
            if (versions.Count == 0 || text.ReadOnly || failed) return;
            string typed = text.Text.Replace("\r", "");
            if (typed.Trim() == "" || typed == Current.Shown) return;
            Current.Type(typed);
        }

        void Typed()
        {
            if (drawing || text.ReadOnly || versions.Count == 0) return;
            changes = Changes.Between(Current.Original.Replace("\r", "").Trim(), text.Text.Replace("\r", ""));
            marks.Enabled = changes != null;
            ShowCounts(text.Text);
        }

        void ShowCounts(string shown)
        {
            int n = Changes.Words(shown);
            // A word for another is one change.
            int c = changes == null ? 0 : changes.Where((p, i) => p.Kind != ' ' && !(p.Kind == '+' && i > 0 && changes[i - 1].Kind == '-')).Count();
            changed.Text = changes == null ? "Too different to compare" : c == 0 ? "No changes" : c == 1 ? "1 change" : c + " changes";
            words.Text = n == 1 ? "1 word" : n + " words";
        }

        new void Move(int step)
        {
            if (Busy || versions.Count == 0) return;
            Keep();
            at = Math.Max(0, Math.Min(versions.Count - 1, at + step));
            failed = false;
            marked = WantsMarks();
            Draw(null);
        }

        // ---- Drawing

        void Draw(string message)
        {
            drawing = true;
            problem = message;
            bool result = message == null && versions.Count > 0;
            string before = (result ? Current.Original : input).Replace("\r", "").Trim();
            string shown = result ? Current.Shown : (message ?? "").Replace("\r", "").Trim();
            changes = result ? Changes.Between(before, shown) : null;
            bool mark = result && marked && changes != null;
            ShowText(mark ? changes : new List<Change> { new Change { Kind = ' ', Text = shown } });
            text.ReadOnly = !result || mark;
            text.BackColor = SystemColors.Window;     // reading alone would make it gray
            Ui.Choose(clean, !mark);
            Ui.Choose(marks, mark);
            clean.Visible = marks.Visible = changed.Visible = words.Visible = result;
            marks.Enabled = changes != null;
            if (result) ShowCounts(shown);
            original.Text = open ? "\u25BE  Original text" : "\u25B8  Original:  " + Regex.Replace(before, @"\s+", " ");
            source.Text = before.Replace("\n", "\r\n");
            source.Visible = open;

            foreach (var pair in styles)
            {
                pair.Value.Enabled = !Busy;
                Ui.Choose(pair.Value, pair.Key == (result ? Current.Style : style));
            }
            if (more != null)
            {
                Style hidden = all.Skip(onLine).FirstOrDefault(s => s.Id == (result ? Current.Style : style));
                more.Text = (hidden == null ? "More" : hidden.Name) + "  \u25BE";
                more.Enabled = !Busy;
                Ui.Choose(more, hidden != null);
            }
            hint.Visible = result && !mark;
            menu.Enabled = language.Enabled = !Busy;
            count.Text = (at + 1) + " / " + versions.Count;
            navigation.Visible = !Busy && versions.Count > 1;
            previous.Enabled = at > 0;
            next.Enabled = at < versions.Count - 1;
            pencil.Visible = result;
            copy.Visible = result;
            retry.Visible = !Busy;
            signIn.Visible = failed && !Busy;
            cancel.Visible = Busy;
            drawing = false;
            Fit(shown);
        }

        // As high as the text needs, unless the person chose a size.
        void Fit(string shown)
        {
            int wide = sized.IsEmpty ? 620 : sized.Width, inside = wide - Padding.Horizontal - 34;
            const TextFormatFlags flags = TextFormatFlags.WordBreak | TextFormatFlags.TextBoxControl | TextFormatFlags.NoPrefix;
            source.Height = Math.Min(110, TextRenderer.MeasureText(source.Text + " ", source.Font, new Size(inside, 0), flags).Height + 6);
            if (!sized.IsEmpty) return;
            // The higher of clean and marked, so that switching between them moves nothing.
            string longest = changes == null ? shown : string.Concat(changes.Select(p => p.Text));
            int high = Math.Max(48, Math.Min(360, TextRenderer.MeasureText(longest + " ", text.Font, new Size(inside, 0), flags).Height + 8));
            int others = 0;
            foreach (Control c in table.Controls)
                if (c != card && (c != source || open)) others += c.GetPreferredSize(new Size(wide - Padding.Horizontal, 0)).Height + c.Margin.Vertical;
            if (open) others += source.Height - source.GetPreferredSize(Size.Empty).Height;
            fitting = true;
            ClientSize = new Size(wide, others + high + 78 + Padding.Vertical);
            fitting = false;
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
                // The spaces around a changed word stay unmarked.
                string word = p.Text.Trim();
                text.Select(from + p.Text.IndexOf(word, StringComparison.Ordinal), word.Length);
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
            text.Select(0, 0);
        }

        protected override bool ProcessCmdKey(ref Message m, Keys key)
        {
            switch (key)
            {
                case Keys.Escape: Close(); return true;
                case Keys.Enter: // While the person writes in the text, Enter makes a new line.
                    if (!failed && text.Focused && !text.ReadOnly) break;
                    if (failed) Again(); else Copy();
                    return true;
                case Keys.Control | Keys.Enter: Copy(); return true;
                case Keys.Control | Keys.R: Again(); return true;
                case Keys.Control | Keys.E: Edit(); return true;
                case Keys.Control | Keys.D: Mark(!marked); return true;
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
            t.Controls.Add(Ui.Small("Change your original text. The AI then writes a new version of it.  (Ctrl+Enter)"));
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
