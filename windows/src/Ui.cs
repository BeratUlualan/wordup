using System;
using System.Drawing;
using System.Drawing.Text;
using System.Linq;
using System.Windows.Forms;

namespace WordUp
{
    /// <summary>What the windows share: fonts, standard Windows icons and buttons.</summary>
    static class Ui
    {
        // The icon fonts of Windows 11 and 10
        static readonly string IconFont = new[] { "Segoe Fluent Icons", "Segoe MDL2 Assets" }
            .FirstOrDefault(n => new InstalledFontCollection().Families.Any(f => f.Name == n));
        static readonly Color Accent = SystemColors.Highlight;

        public static void Setup(Form form, string title)
        {
            form.Text = title;
            form.Font = SystemFonts.MessageBoxFont;
            form.AutoScaleMode = AutoScaleMode.Font;
            form.FormBorderStyle = FormBorderStyle.FixedDialog;
            form.MaximizeBox = form.MinimizeBox = form.ShowIcon = false;
            form.StartPosition = FormStartPosition.CenterScreen;
            form.BackColor = SystemColors.Window;
            form.KeyPreview = true;
            form.AutoSize = true;
            form.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            form.Padding = new Padding(12);
        }

        public static Button Button(string text, Action click, ToolTip tips = null, string tip = "")
        {
            var b = new Button { Text = text, AutoSize = true, MinimumSize = new Size(84, 30), FlatStyle = FlatStyle.System };
            b.Click += (s, e) => click();
            if (tips != null && tip != "") tips.SetToolTip(b, tip);
            return b;
        }

        public static Button Icon(string glyph, string fallback, Action click, ToolTip tips, string tip)
        {
            var b = new Button
            {
                Text = IconFont != null ? glyph : fallback, Size = new Size(32, 30), FlatStyle = FlatStyle.Flat,
                Font = IconFont != null ? new Font(IconFont, 10f) : SystemFonts.MessageBoxFont, AccessibleName = tip
            };
            b.FlatAppearance.BorderSize = 0;
            b.Click += (s, e) => click();
            tips.SetToolTip(b, tip);
            return b;
        }

        /// <summary>Marks the main button, or the style on screen, with the accent color.</summary>
        public static void Highlight(Button b, bool on)
        {
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderColor = on ? Accent : SystemColors.ControlLight;
            b.BackColor = on ? Accent : SystemColors.Control;
            b.ForeColor = on ? SystemColors.HighlightText : SystemColors.ControlText;
        }

        public static Label Small(string text)
        {
            return new Label { Text = text, AutoSize = true, ForeColor = SystemColors.GrayText, Margin = new Padding(3, 8, 3, 2), UseMnemonic = false };
        }

        public static TableLayoutPanel Table(int columns)
        {
            return new TableLayoutPanel { ColumnCount = columns, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, Dock = DockStyle.Fill, Margin = Padding.Empty };
        }

        public static FlowLayoutPanel Row(params Control[] controls)
        {
            var row = new FlowLayoutPanel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, WrapContents = false, Margin = Padding.Empty };
            row.Controls.AddRange(controls);
            return row;
        }

        /// <summary>A row with some controls at the left edge and some at the right.</summary>
        public static TableLayoutPanel Sides(Control left, Control right)
        {
            TableLayoutPanel t = Table(2);
            t.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            t.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
            t.Controls.Add(left, 0, 0);
            t.Controls.Add(right, 1, 0);
            left.Anchor = AnchorStyles.Left;
            right.Anchor = AnchorStyles.Right;
            return t;
        }
    }
}
