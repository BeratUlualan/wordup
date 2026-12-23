using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace WordUp
{
    class SettingsForm : Form
    {
        class OwnStyle { public string Id, Name, Text; }
        const int MostStyles = 8;
        const int Wide = 460;
        readonly ComboBox provider = List(), model = Typed(), first = List(), language = Typed(), which = List();
        readonly TextBox custom = new TextBox { Width = Wide };
        readonly TextBox style = new TextBox { Width = Wide, Height = 90, Multiline = true, AcceptsReturn = true, ScrollBars = ScrollBars.Vertical };
        readonly TextBox title = new TextBox { Width = Wide - 94, MaxLength = 24 };
        readonly Button remove;
        readonly OwnStyle common = new OwnStyle { Name = "Normal, Shorter, Formal, Friendlier and Natural", Text = Settings.HowToRewrite };
        readonly List<OwnStyle> mine = Settings.MyStyles.Select(s => new OwnStyle { Id = s.Id, Name = s.Name, Text = Settings.MyStyle(s.Id) }).ToList();
        OwnStyle editing;
        string firstId = Settings.FirstStyle;
        bool filling;
        readonly Dictionary<string, string> models = new Dictionary<string, string>();
        int index;

        static ComboBox List() { return new ComboBox { Width = Wide, DropDownStyle = ComboBoxStyle.DropDownList }; }
        static ComboBox Typed() { return new ComboBox { Width = Wide, DropDownStyle = ComboBoxStyle.DropDown, MaxDropDownItems = 14 }; }

        public SettingsForm()
        {
            Ui.Setup(this, "WordUp settings");
            TopMost = true;
            foreach (Provider p in Shared.Providers)
            {
                models[p.Id] = Settings.Model(p.Id);
                provider.Items.Add(p.Name + (Tools.Installed(p) ? "" : " - not connected"));
            }
            index = Shared.Providers.IndexOf(Settings.Provider);
            provider.SelectedIndex = index;
            ShowModels();
            provider.SelectedIndexChanged += (s, e) => { KeepModel(); index = provider.SelectedIndex; ShowModels(); };

            custom.Text = Settings.Get("custom.txt");
            language.Items.AddRange(Shared.Languages);
            language.Text = Settings.Language == "" ? Shared.Languages[0] : Settings.Language;
            remove = Ui.Button("Remove", RemoveStyle);
            editing = common;
            ShowStyles();
            which.SelectedIndexChanged += (s, e) => PickStyle();

            TableLayoutPanel t = Ui.Table(1);
            Add(t, "AI subscription", provider);
            Add(t, "Model (pick one, or type a name)", model);
            Add(t, "Your own command, used only with \"Other\". It gets the prompt on stdin.", custom);
            Add(t, "First rewrite (the popup has buttons for the others)", first);
            Add(t, "Write in (pick a language, or type one). Grammar never translates.", language);
            // One text box for the instructions of all styles that can be changed: the common ones, then your own.
            Add(t, "How to rewrite in", which);
            t.Controls.Add(Ui.Row(title, remove));
            t.Controls.Add(style);
            Button save = Ui.Button("Save", () => Save(false)), cancel = Ui.Button("Cancel", Close);
            Ui.Highlight(save, true);
            CancelButton = cancel;
            t.Controls.Add(Ui.Sides(Ui.Row(Ui.Button("Save and sign in", () => Save(true))), Ui.Row(cancel, save)));
            Controls.Add(t);
            // Bring the lists up to date for next time.
            ThreadPool.QueueUserWorkItem(_ => { foreach (Provider p in Shared.Providers) Tools.RefreshModels(p); });
        }

        static void Add(TableLayoutPanel t, string title, Control control)
        {
            t.Controls.Add(Ui.Small(title));
            t.Controls.Add(control);
        }

        void ShowModels()
        {
            string id = Shared.Providers[index].Id;
            model.Items.Clear();
            model.Items.Add("Default");
            model.Items.AddRange(Settings.Get(Path.Combine("model-lists", id + ".txt")).Split('\n').Where(m => m != "").ToArray());
            model.Text = models[id] == "" ? "Default" : models[id];
        }

        void KeepModel()
        {
            string name = model.Text.Trim();
            models[Shared.Providers[index].Id] = name == "Default" ? "" : name;
        }

        // ---- Styles

        List<Style> Choices()
        {
            return Shared.Styles.Concat(mine.Select(m => new Style { Id = m.Id, Name = m.Name })).ToList();
        }

        void KeepStyle()
        {
            firstId = Choices()[System.Math.Max(0, System.Math.Min(first.SelectedIndex, Choices().Count - 1))].Id;
            editing.Text = style.Text.Replace("\r", "");
            if (editing == common) return;
            string wanted = Regex.Replace(title.Text, @"\s+", " ").Trim();
            if (wanted == "") wanted = "My style";
            var taken = new HashSet<string>(Choices().Where(c => c.Id != editing.Id).Select(c => c.Name));
            string name = wanted;
            for (int n = 2; taken.Contains(name); n++) name = wanted + " " + n;
            editing.Name = name;
        }

        void ShowStyles()
        {
            filling = true;
            first.Items.Clear();
            first.Items.AddRange(Choices().Select(c => (object)c.Name).ToArray());
            first.SelectedIndex = System.Math.Max(0, Choices().FindIndex(c => c.Id == firstId));
            which.Items.Clear();
            which.Items.Add(common.Name);
            which.Items.AddRange(mine.Select(m => (object)m.Name).ToArray());
            if (mine.Count < MostStyles) which.Items.Add("New style...");
            which.SelectedIndex = mine.IndexOf(editing) + 1;
            title.Text = editing == common ? "" : editing.Name;
            title.Enabled = remove.Enabled = editing != common;
            style.Text = editing.Text.Replace("\n", "\r\n");
            filling = false;
        }

        void PickStyle()
        {
            if (filling) return;
            int picked = which.SelectedIndex;
            KeepStyle();
            if (picked > mine.Count)
            {
                int last = mine.Select(m => { int n; return int.TryParse(m.Id.Substring(3), out n) ? n : 0; }).DefaultIfEmpty(0).Max();
                editing = new OwnStyle { Id = "my-" + (last + 1), Name = "", Text = Shared.Text("styles/normal.txt") };
                mine.Add(editing);
                title.Text = "My style";
                style.Text = editing.Text;
                KeepStyle();                          // gives it a name that is free
            }
            else editing = picked == 0 ? common : mine[picked - 1];
            ShowStyles();
            if (editing != common) { title.Focus(); title.SelectAll(); }
        }

        void RemoveStyle()
        {
            KeepStyle();
            mine.Remove(editing);
            editing = common;
            ShowStyles();
        }

        void Save(bool signIn)
        {
            KeepModel();
            KeepStyle();
            foreach (var pair in models) Settings.Set(Path.Combine("models", pair.Key + ".txt"), pair.Value);
            string name = Regex.Replace(language.Text, @"\s+", " ").Trim();
            Settings.Set("language.txt", name == Shared.Languages[0] ? "" : name);
            Settings.Set("first-style.txt", firstId);
            Settings.Set("custom.txt", custom.Text);
            if (common.Text.Trim() != "") Settings.Set("style.txt", common.Text);
            foreach (Style old in Settings.MyStyles.Where(o => mine.All(m => m.Id != o.Id)))
                File.Delete(Path.Combine(Settings.Folder, "styles", old.Id + ".txt"));
            foreach (OwnStyle m in mine) Settings.Set(Path.Combine("styles", m.Id + ".txt"), m.Text.Trim() == "" ? common.Text : m.Text);
            Settings.Set("styles.tsv", string.Join("\n", mine.Select(m => m.Id + "\t" + m.Name)));
            Settings.Set("provider.txt", Shared.Providers[index].Id);
            if (signIn) Connect.Open();
            // After signing in, the person presses Retry themselves.
            DialogResult = signIn ? DialogResult.Cancel : DialogResult.OK;
        }
    }
}
