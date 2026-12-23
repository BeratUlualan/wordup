using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;

namespace WordUp
{
    /// <summary>One AI from shared/providers.tsv.</summary>
    class Provider
    {
        public string Id, Name, Command, Login, Install, Note;
    }

    /// <summary>One style button from shared/styles.tsv.</summary>
    class Style
    {
        public string Id, Name, Tip;
    }

    /// <summary>The files in shared/, which all platforms use.</summary>
    static class Shared
    {
        public static readonly string Folder = FindFolder();
        public static readonly List<Provider> Providers = Rows("providers.tsv").Select(p => new Provider
        {
            Id = p[0], Name = p[1], Command = p[2], Login = p[3], Install = p[5], Note = p[6]
        }).ToList();
        public static readonly List<Style> Styles = Rows("styles.tsv").Select(p => new Style
        {
            Id = p[0], Name = p[1], Tip = p[2]
        }).ToList();
        public static readonly string[] Languages = Text("languages.txt").Split('\n');

        public static string Text(string name)
        {
            return File.ReadAllText(Path.Combine(Folder, name), Encoding.UTF8).Replace("\r", "").Trim();
        }

        static IEnumerable<string[]> Rows(string name)
        {
            return Text(name).Split('\n').Where(l => !l.StartsWith("#"))
                .Select(l => l.Split('\t').Select(c => c == "-" ? "" : c).ToArray());
        }

        // Next to the program once installed, or in the project while developing
        static string FindFolder()
        {
            string dir = AppDomain.CurrentDomain.BaseDirectory;
            while (dir != null && !File.Exists(Path.Combine(dir, "shared", "providers.tsv"))) dir = Path.GetDirectoryName(dir);
            if (dir == null) throw new FileNotFoundException("The shared folder is missing. Install WordUp again.");
            return Path.Combine(dir, "shared");
        }
    }

    /// <summary>The person's settings: small text files, with the same names on every platform.</summary>
    static class Settings
    {
        public static readonly string Folder = Environment.GetEnvironmentVariable("WORDUP_DIR") ??
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WordUp");

        public static string Get(string name)
        {
            string path = Path.Combine(Folder, name);
            return File.Exists(path) ? File.ReadAllText(path, Encoding.UTF8).Replace("\r", "").Trim() : "";
        }

        public static void Set(string name, string value)
        {
            string path = Path.Combine(Folder, name);
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            File.WriteAllText(path, value.Trim() + "\n", new UTF8Encoding(false));
        }

        public static Provider Provider
        {
            get
            {
                string id = Get("provider.txt");
                return Shared.Providers.FirstOrDefault(p => p.Id == id) ?? Shared.Providers[0];
            }
        }
        public static string Model(string provider) { return Get(Path.Combine("models", provider + ".txt")); }
        public static string Language { get { return Get("language.txt"); } }
        public static string FirstStyle
        {
            get { string s = Get("first-style.txt"); return s == "" ? "normal" : s; }
        }
        public static string HowToRewrite
        {
            get { string s = Get("style.txt"); return s == "" ? Shared.Text("styles/normal.txt") : s; }
        }
    }
}
