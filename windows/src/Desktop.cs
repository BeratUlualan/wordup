using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace WordUp
{
    /// <summary>The clipboard. Another program can hold it for a moment, so every call tries a few times.</summary>
    static class Clip
    {
        public static string Read()
        {
            return Try(() => Clipboard.ContainsText() ? Clipboard.GetText() : "") ?? "";
        }
        public static void Write(string text)
        {
            Try(() => { Clipboard.SetText(text.Replace("\r", "").Replace("\n", "\r\n")); return ""; });
        }
        public static T Try<T>(Func<T> action) where T : class
        {
            for (int i = 0; i < 10; i++)
            {
                try { return action(); }
                catch (ExternalException) { Thread.Sleep(50); }
            }
            return null;
        }
    }

    /// <summary>Reads the text selected in another app, by asking the app to copy it.</summary>
    static class Selection
    {
        [StructLayout(LayoutKind.Sequential)]
        struct KeyInput { public ushort Key, Scan; public uint Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Sequential)]
        struct MouseInput { public int X, Y; public uint Data, Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Explicit)]
        struct Union { [FieldOffset(0)] public MouseInput Mouse; [FieldOffset(0)] public KeyInput Key; }
        [StructLayout(LayoutKind.Sequential)]
        struct Input { public uint Type; public Union Data; }

        [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint count, Input[] inputs, int size);
        [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
        [DllImport("user32.dll")] static extern uint GetClipboardSequenceNumber();

        const ushort Control = 0x11, Insert = 0x2D;
        const uint Extended = 1, Up = 2;

        static Input Press(ushort key, uint flags)
        {
            var i = new Input { Type = 1 };
            i.Data.Key = new KeyInput { Key = key, Flags = flags };
            return i;
        }

        public static string Read()
        {
            // The keys of the shortcut are still down. Wait until they are up, or they would join in.
            for (int i = 0; i < 100; i++)
            {
                bool down = false;
                foreach (int key in new[] { 0x10, 0x11, 0x12, 0x5B, 0x5C }) down |= (GetAsyncKeyState(key) & 0x8000) != 0;
                if (!down) break;
                Thread.Sleep(20);
            }
            object before = Clip.Try(() => Keep());
            uint number = GetClipboardSequenceNumber();
            // Ctrl+Insert copies like Ctrl+C. In a terminal, Ctrl+C without a selection would stop the program there.
            var keys = new[] { Press(Control, 0), Press(Insert, Extended), Press(Insert, Extended | Up), Press(Control, Up) };
            SendInput((uint)keys.Length, keys, Marshal.SizeOf(typeof(Input)));
            for (int i = 0; i < 40 && GetClipboardSequenceNumber() == number; i++) Thread.Sleep(20);
            if (GetClipboardSequenceNumber() == number) return "";
            Thread.Sleep(50);
            string text = Clip.Read();
            if (before != null) Clip.Try(() => { Clipboard.SetDataObject(before, true); return ""; });
            return text;
        }

        // What was on the clipboard, to put it back
        static object Keep()
        {
            if (Clipboard.ContainsText()) return Clipboard.GetText();
            if (Clipboard.ContainsImage()) return Clipboard.GetImage();
            if (!Clipboard.ContainsFileDropList()) return null;
            var data = new DataObject();
            data.SetFileDropList(Clipboard.GetFileDropList());
            return data;
        }
    }

    /// <summary>Opens the sign-in in a PowerShell window, since it may ask questions.</summary>
    static class Connect
    {
        public static void Open()
        {
            string script = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "connect.ps1");
            Process.Start("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\"");
        }
    }

    /// <summary>Waits in the notification area for the two shortcuts.</summary>
    class Tray : Form
    {
        [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
        [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr window, int id);
        // Ctrl+Alt+Shift, because Ctrl+Alt alone types letters on some keyboards
        const uint Modifiers = 1 | 2 | 4 | 0x4000;
        const int HotKey = 0x312;

        readonly NotifyIcon icon = new NotifyIcon { Text = "WordUp", Icon = System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath) };
        readonly bool registered;

        public Tray()
        {
            ShowInTaskbar = false;
            var menu = new ContextMenuStrip();
            menu.Items.Add("Rewrite copied text", null, (s, e) => Open(Clip.Read()));
            menu.Items.Add("Settings...", null, (s, e) => { using (var f = new SettingsForm()) f.ShowDialog(); });
            menu.Items.Add("Quit WordUp", null, (s, e) => Application.Exit());
            icon.ContextMenuStrip = menu;
            icon.Visible = true;
            registered = RegisterHotKey(Handle, 1, Modifiers, 'R') & RegisterHotKey(Handle, 2, Modifiers, 'C');
            if (!registered)
                icon.ShowBalloonTip(8000, "WordUp", "Another program uses Ctrl+Alt+Shift+R or C. You can still use this icon's menu.", ToolTipIcon.Warning);
        }

        protected override void SetVisibleCore(bool value) { base.SetVisibleCore(false); }

        static void Open(string text) { new PopupForm(text).Show(); }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == HotKey) Open((int)m.WParam == 1 ? Selection.Read() : Clip.Read());
            base.WndProc(ref m);
        }

        protected override void Dispose(bool disposing)
        {
            UnregisterHotKey(Handle, 1);
            UnregisterHotKey(Handle, 2);
            icon.Dispose();
            base.Dispose(disposing);
        }
    }
}
