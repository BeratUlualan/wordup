using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace WordUp
{
    /// <summary>Everything that was on the clipboard, byte for byte: formatted text, spreadsheet cells, pictures, files.
    /// WordUp borrows the clipboard for a moment to read the selection, and then puts this back.</summary>
    sealed class SavedClipboard
    {
        [DllImport("user32.dll")] static extern bool OpenClipboard(IntPtr window);
        [DllImport("user32.dll")] static extern bool CloseClipboard();
        [DllImport("user32.dll")] static extern bool EmptyClipboard();
        [DllImport("user32.dll")] static extern uint EnumClipboardFormats(uint format);
        [DllImport("user32.dll")] static extern IntPtr GetClipboardData(uint format);
        [DllImport("user32.dll")] static extern IntPtr SetClipboardData(uint format, IntPtr data);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClipboardFormatName(uint format, StringBuilder name, int size);
        [DllImport("kernel32.dll")] static extern IntPtr GlobalAlloc(uint flags, UIntPtr size);
        [DllImport("kernel32.dll")] static extern IntPtr GlobalFree(IntPtr memory);
        [DllImport("kernel32.dll")] static extern IntPtr GlobalLock(IntPtr memory);
        [DllImport("kernel32.dll")] static extern bool GlobalUnlock(IntPtr memory);
        [DllImport("kernel32.dll")] static extern UIntPtr GlobalSize(IntPtr memory);
        [DllImport("gdi32.dll")] static extern IntPtr CopyEnhMetaFile(IntPtr picture, string file);
        [DllImport("gdi32.dll")] static extern bool DeleteEnhMetaFile(IntPtr picture);

        const uint EnhancedMetafile = 14, Moveable = 2;
        // These point into the program that copied, and mean nothing once the clipboard has changed.
        static readonly HashSet<string> Links = new HashSet<string>
        {
            "DataObject", "Ole Private Data", "Embed Source", "Native", "Link Source", "Link Source Descriptor", "ObjectLink", "OwnerLink"
        };

        readonly List<KeyValuePair<uint, byte[]>> data = new List<KeyValuePair<uint, byte[]>>();
        IntPtr drawing;

        SavedClipboard() { }

        // Another program can hold the clipboard for a moment.
        static bool Open()
        {
            for (int i = 0; i < 20; i++)
            {
                if (OpenClipboard(IntPtr.Zero)) return true;
                Thread.Sleep(25);
            }
            return false;
        }

        /// <summary>Null if the clipboard couldn't be read. Then it must not be changed either.</summary>
        public static SavedClipboard Keep()
        {
            if (!Open()) return null;
            var saved = new SavedClipboard();
            try
            {
                for (uint format = EnumClipboardFormats(0); format != 0; format = EnumClipboardFormats(format))
                {
                    if (format == EnhancedMetafile)
                    {
                        IntPtr picture = GetClipboardData(format);
                        if (picture != IntPtr.Zero) saved.drawing = CopyEnhMetaFile(picture, null);
                    }
                    else if (IsMemory(format)) saved.Add(format);
                }
            }
            finally { CloseClipboard(); }
            return saved;
        }

        // The other formats are handles to pictures. Windows makes those itself from the ones kept here.
        static bool IsMemory(uint format)
        {
            if (format == 2 || format == 3 || format == 9 || (format >= 0x80 && format <= 0x8F) || (format >= 0x200 && format <= 0x3FF)) return false;
            if (format < 0xC000) return true;
            var name = new StringBuilder(256);
            GetClipboardFormatName(format, name, name.Capacity);
            return !Links.Contains(name.ToString());
        }

        void Add(uint format)
        {
            IntPtr memory = GetClipboardData(format);
            if (memory == IntPtr.Zero) return;
            ulong size = GlobalSize(memory).ToUInt64();
            if (size == 0 || size > int.MaxValue) return;
            IntPtr from = GlobalLock(memory);
            if (from == IntPtr.Zero) return;
            try
            {
                var bytes = new byte[(int)size];
                Marshal.Copy(from, bytes, 0, bytes.Length);
                data.Add(new KeyValuePair<uint, byte[]>(format, bytes));
            }
            finally { GlobalUnlock(memory); }
        }

        public void PutBack()
        {
            if (!Open()) return;
            try
            {
                EmptyClipboard();
                foreach (var item in data)
                {
                    IntPtr memory = GlobalAlloc(Moveable, new UIntPtr((uint)item.Value.Length));
                    if (memory == IntPtr.Zero) continue;
                    IntPtr to = GlobalLock(memory);
                    if (to != IntPtr.Zero)
                    {
                        Marshal.Copy(item.Value, 0, to, item.Value.Length);
                        GlobalUnlock(memory);
                    }
                    // From here on the memory belongs to Windows, unless this fails.
                    if (to == IntPtr.Zero || SetClipboardData(item.Key, memory) == IntPtr.Zero) GlobalFree(memory);
                }
                if (drawing != IntPtr.Zero && SetClipboardData(EnhancedMetafile, drawing) == IntPtr.Zero) DeleteEnhMetaFile(drawing);
                drawing = IntPtr.Zero;
            }
            finally { CloseClipboard(); }
        }
    }
}
