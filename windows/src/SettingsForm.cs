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
        const int Wide = 460;
        readonly ComboBox provider = List(), model = Typed(), first = List(), language = Typed();
        readonly TextBox custom = new TextBox { Width = Wide };
        readonly TextBox style = new TextBox { Width = Wide, Height = 90, Multiline = true, AcceptsReturn = true, ScrollBars = ScrollBars.Vertical };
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
            first.Items.AddRange(Shared.Styles.Select(s => (object)s.Name).ToArray());
            first.SelectedIndex = System.Math.Max(0, Shared.Styles.FindIndex(s => s.Id == Settings.FirstStyle));
            language.Items.AddRange(Shared.Languages);
            language.Text = Settings.Language == "" ? Shared.Languages[0] : Settings.Language;
            style.Text = Settings.HowToRewrite.Replace("\n", "\r\n");

            TableLayoutPanel t = Ui.Table(1);
            Add(t, "AI subscription", provider);
            Add(t, "Model (pick one, or type a name)", model);
            Add(t, "Your own command, used only with \"Other\". It gets the prompt on stdin.", custom);
            Add(t, "First rewrite (the popup has buttons for the others)", first);
            Add(t, "Write in (pick a language, or type one). Grammar never translates.", language);
            Add(t, "How to rewrite (not used by Grammar and AI prompt)", style);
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

        void Save(bool signIn)
        {
            KeepModel();
            foreach (var pair in models) Settings.Set(Path.Combine("models", pair.Key + ".txt"), pair.Value);
            string name = Regex.Replace(language.Text, @"\s+", " ").Trim();
            Settings.Set("language.txt", name == Shared.Languages[0] ? "" : name);
            Settings.Set("first-style.txt", Shared.Styles[first.SelectedIndex].Id);
            Settings.Set("custom.txt", custom.Text);
            if (style.Text.Trim() != "") Settings.Set("style.txt", style.Text.Replace("\r", ""));
            Settings.Set("provider.txt", Shared.Providers[index].Id);
            if (signIn) Connect.Open();
            // After signing in, the person presses Retry themselves.
            DialogResult = signIn ? DialogResult.Cancel : DialogResult.OK;
        }
    }
}
