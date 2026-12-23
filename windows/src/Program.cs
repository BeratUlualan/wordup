using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("WordUp")]
[assembly: AssemblyProduct("WordUp")]
[assembly: AssemblyVersion("1.0.0.0")]

namespace WordUp
{
    /// <summary>
    /// WordUp.exe                  wait in the notification area for the shortcuts
    /// WordUp.exe --text TEXT      open the popup for TEXT
    /// WordUp.exe --settings       open the settings window
    /// WordUp.exe --print [STYLE]  rewrite stdin to stdout
    /// WordUp.exe --providers      list the AIs as id|name|1 or 0
    /// WordUp.exe --models         refresh the lists of models that settings offers
    /// </summary>
    static class Program
    {
        [System.Runtime.InteropServices.DllImport("user32.dll")] static extern bool SetProcessDPIAware();

        [STAThread]
        static int Main(string[] args)
        {
            string mode = args.Length > 0 ? args[0] : "";
            if (mode == "--print" || mode == "--providers" || mode == "--models") return Run(mode, args);

            if (Environment.OSVersion.Platform == PlatformID.Win32NT) SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            if (mode == "--text") Application.Run(new PopupForm(args[1]));
            else if (mode == "--settings") Application.Run(new SettingsForm());
            else
            {
                bool only;
                using (new Mutex(true, "WordUp-is-running", out only))
                    if (only) using (var tray = new Tray()) Application.Run(tray);
            }
            return 0;
        }

        static int Run(string mode, string[] args)
        {
            var utf8 = new UTF8Encoding(false);
            using (var output = new StreamWriter(Console.OpenStandardOutput(), utf8))
            {
                if (mode == "--providers")
                    foreach (Provider p in Shared.Providers) output.WriteLine(p.Id + "|" + p.Name + "|" + (Tools.Installed(p) ? "1" : "0"));
                else if (mode == "--models")
                    foreach (Provider p in Shared.Providers) Tools.RefreshModels(p);
                else
                {
                    string text = new StreamReader(Console.OpenStandardInput(), utf8).ReadToEnd().TrimEnd('\r', '\n');
                    string style = args.Length > 1 ? args[1] : Settings.FirstStyle;
                    try { output.WriteLine(Rewriter.Rewrite(text, style, Enumerable.Empty<Version>(), CancellationToken.None)); }
                    catch (Exception e) { output.WriteLine(e.Message); return 1; }
                }
            }
            return 0;
        }
    }
}
