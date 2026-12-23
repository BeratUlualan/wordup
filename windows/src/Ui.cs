using System;
using System.Drawing;
using System.Text.RegularExpressions;
using System.IO;
using System.Globalization;
using System.Drawing.Drawing2D;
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
            if (click != null) b.Click += (s, e) => click();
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

        /// <summary>A button with a drawing from shared/icons: one path of straight lines, 16 by 16.</summary>
        public static Button Drawing(string file, Action click, ToolTip tips, string tip)
        {
            Button b = Icon("", "", click, tips, tip);
            string d = Regex.Match(Shared.Text(Path.Combine("icons", file)), " d=\"([^\"]+)\"").Groups[1].Value;
            PointF[][] shapes = d.Split(new[] { 'Z' }, StringSplitOptions.RemoveEmptyEntries)
                .Select(s => Regex.Matches(s, @"([\d.]+) ([\d.]+)").Cast<Match>()
                    .Select(m => new PointF(Number(m.Groups[1].Value), Number(m.Groups[2].Value))).ToArray())
                .Where(s => s.Length > 2).ToArray();
            b.Paint += (o, e) =>
            {
                float scale = b.Font.Height / 16f * 1.1f;
                using (var path = new GraphicsPath(FillMode.Alternate))
                using (var brush = new SolidBrush(b.Enabled ? b.ForeColor : SystemColors.GrayText))
                {
                    foreach (PointF[] shape in shapes) path.AddPolygon(shape);
                    e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
                    e.Graphics.TranslateTransform((b.Width - 16 * scale) / 2, (b.Height - 16 * scale) / 2);
                    e.Graphics.ScaleTransform(scale, scale);
                    e.Graphics.FillPath(brush, path);
                }
            };
            return b;
        }
        static float Number(string text) { return float.Parse(text, CultureInfo.InvariantCulture); }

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

        /// <summary>A flat button for a choice, such as a style. Only Copy has the accent color.</summary>
        public static Button Pill(string text, Action click, ToolTip tips, string tip)
        {
            Button b = Button(text, click, tips, tip);
            b.UseMnemonic = false;
            b.MinimumSize = new Size(48, 28);
            b.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            b.Padding = new Padding(4, 0, 4, 0);
            b.Margin = new Padding(3, 3, 3, 3);
            b.FlatStyle = FlatStyle.Flat;
            b.FlatAppearance.BorderSize = 0;
            Choose(b, false);
            return b;
        }
        public static void Choose(Button b, bool on)
        {
            b.BackColor = on ? ControlPaint.LightLight(Accent) : SystemColors.Control;
            b.ForeColor = on ? ControlPaint.Dark(Accent, 0.1f) : SystemColors.ControlText;
        }

        /// <summary>A flat menu with a list to choose from.</summary>
        public static ComboBox Menu(int width)
        {
            return new ComboBox { Width = width, DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, MaxDropDownItems = 16, TabStop = false };
        }

        /// <summary>Adds a row that is as high as its content, or one that takes the room that is left.</summary>
        public static void AddRow(TableLayoutPanel t, Control c, bool rest = false)
        {
            t.RowCount = t.Controls.Count + 1;
            t.RowStyles.Add(rest ? new RowStyle(SizeType.Percent, 100) : new RowStyle(SizeType.AutoSize));
            t.Controls.Add(c, 0, t.RowCount - 1);
        }

        /// <summary>A small line in the middle that opens a web page.</summary>
        public static LinkLabel Link(string text, string address)
        {
            var link = new LinkLabel { Text = text, AutoSize = true, LinkColor = SystemColors.GrayText, Anchor = AnchorStyles.None, TabStop = false, Margin = new Padding(3, 6, 3, 0) };
            link.Font = new Font(SystemFonts.MessageBoxFont.FontFamily, SystemFonts.MessageBoxFont.Size * 0.9f);
            link.LinkClicked += (s, e) => System.Diagnostics.Process.Start(address);
            return link;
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
