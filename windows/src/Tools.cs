using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

namespace WordUp
{
    /// <summary>Finds and runs the AI makers' command-line tools. Their sign-in stays with them:
    /// WordUp never sees a password or token.</summary>
    static class Tools
    {
        static readonly bool Windows = Environment.OSVersion.Platform == PlatformID.Win32NT;

        // Read again every time, so that a tool installed a moment ago is found.
        static IEnumerable<string> Folders()
        {
            string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            string roaming = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            var path = new StringBuilder(Environment.GetEnvironmentVariable("PATH"));
            if (Windows)
                foreach (var target in new[] { EnvironmentVariableTarget.User, EnvironmentVariableTarget.Machine })
                    path.Append(Path.PathSeparator).Append(Environment.GetEnvironmentVariable("PATH", target));
            return path.ToString().Split(Path.PathSeparator).Concat(new[]
            {
                Path.Combine(home, ".local", "bin"), Path.Combine(roaming, "npm"),
                Path.Combine(local, "agy", "bin"), Path.Combine(local, "cursor-agent"),
                Path.Combine(home, ".grok", "bin"), Path.Combine(home, ".kimi-code", "bin"),
                Path.Combine(local, "Programs", "Ollama"), Path.Combine(local, "Microsoft", "WinGet", "Links")
            }).Where(f => f.Trim() != "").Select(f => Environment.ExpandEnvironmentVariables(f.Trim().Trim('"')));
        }

        public static string Find(string command)
        {
            string[] endings = Windows ? new[] { ".exe", ".cmd", ".bat" } : new[] { "" };
            foreach (string folder in Folders())
                foreach (string ending in endings)
                {
                    try
                    {
                        string file = Path.Combine(folder, command + ending);
                        if (File.Exists(file)) return file;
                    }
                    catch (ArgumentException) { }   // a broken entry in PATH
                }
            return null;
        }

        public static bool Installed(Provider p) { return p.Command == "" || Find(p.Command) != null; }

        static string Quote(string arg)
        {
            return arg != "" && Regex.IsMatch(arg, @"^[\w.:/=@+,\\-]+$") ? arg : "\"" + arg.Replace("\"", "\\\"") + "\"";
        }

        /// <summary>The arguments that make each tool answer one prompt from stdin, without using tools.</summary>
        static List<string> Arguments(Provider p)
        {
            const string stdin = "Follow the instructions given on standard input.";
            string model = Settings.Model(p.Id);
            var a = new List<string>();
            switch (p.Id)
            {
                case "claude":
                    a.AddRange(new[] { "-p", "--safe-mode", "--tools", "", "--no-session-persistence",
                        "--system-prompt", "You rewrite text exactly as the instructions say." });
                    break;
                case "codex":
                    // The sandbox stops it from changing files. Without these tools it can't read them either.
                    a.AddRange(new[] { "exec", "-s", "read-only", "--skip-git-repo-check", "--ephemeral",
                        "-c", "web_search=disabled",
                        "--ignore-user-config", "--color", "never" });
                    foreach (string feature in CodexTools()) a.AddRange(new[] { "--disable", feature });
                    break;
                case "antigravity": a.AddRange(new[] { "-p", stdin, "--mode", "plan", "--sandbox" }); break;
                case "gemini": a.AddRange(new[] { "-p", stdin, "--skip-trust", "-e", "none" }); break;
                case "copilot":
                    a.AddRange(new[] { "-s", "--available-tools=", "--no-custom-instructions", "--disable-builtin-mcps", "--no-color" });
                    break;
                case "cursor":
                    a.AddRange(new[] { "-p", "--mode", "ask", "--trust", "--output-format", "text" });
                    break;
                case "grok":
                    // --tools must name a real tool, or all stay available. So allow one and remove it again.
                    a.AddRange(new[] { "-p", "--verbatim", "--system-prompt-override", Shared.Text("system.txt"),
                        "--tools", "todo_write", "--disallowed-tools", "todo_write,search_tool,use_tool", "--deny", "*",
                        "--no-memory", "--no-subagents", "--no-plan", "--disable-web-search" });
                    break;
                case "kimi":          // the agent file has no tools
                    a.AddRange(new[] { "-p", "--stdin", "--agent-file", Path.Combine(Shared.Folder, "kimi-agent.md") });
                    break;
                case "mistral":       // nobody is there to approve a tool, so with "ask" every command is refused
                    a.AddRange(new[] { "-p", "--approval-policy", "ask", "--enabled-tools", "none",
                        "--system-prompt-file", Path.Combine(Shared.Folder, "system.txt") });
                    break;
                case "ollama":
                    if (model == "") model = LocalModels().FirstOrDefault();
                    if (model == null) throw new Exception("Ollama isn't running, or has no model yet. Open Ollama, then press Sign in to download one.");
                    a.AddRange(new[] { "run", model, "--think=false", "--hidethinking", "--nowordwrap", "--keepalive", "30m" });
                    model = "";
                    break;
            }
            if (model != "" && p.Id != "custom") a.AddRange(new[] { "--model", model });
            if (p.Id == "codex") a.Add("-");
            if (p.Id == "cursor") a.Add(stdin);
            return a;
        }

        /// <summary>Sends the prompt to the chosen AI. Returns its answer or throws with a message for the person.</summary>
        public static string Ask(string prompt, CancellationToken cancel)
        {
            Provider p = Settings.Provider;
            if (p.Id == "custom")
            {
                string command = Settings.Get("custom.txt");
                if (command == "") throw new Exception("Type your own command in Settings first.");
                return Windows ? Run("cmd.exe", "/d /s /c \"" + command + "\"", prompt, 90, cancel)
                               : Run("/bin/bash", "-c " + Quote(command), prompt, 90, cancel);
            }
            if (!Installed(p)) throw new Exception(p.Name + " isn't connected yet. Press Sign in to connect it.");
            try
            {
                // A model on this computer has to load first.
                string answer = Run(Find(p.Command), string.Join(" ", Arguments(p).Select(Quote)), prompt, p.Id == "ollama" ? 300 : 90, cancel);
                // Kimi puts a bullet before its answer and indents the rest.
                return p.Id == "kimi" ? Regex.Replace(answer, "^(\u2022 |  )", "", RegexOptions.Multiline) : answer;
            }
            catch (OperationCanceledException) { throw; }
            catch (Exception e)
            {
                if (p.Id == "ollama") throw;
                throw new Exception(e.Message + "\nIf you aren't signed in to " + p.Name + ", press Sign in.");
            }
        }

        static string Run(string file, string arguments, string input, int seconds, CancellationToken cancel)
        {
            // Batch files, which npm makes, only run through cmd.
            if (Regex.IsMatch(file, @"\.(cmd|bat)$", RegexOptions.IgnoreCase))
            {
                arguments = "/d /s /c \"\"" + file + "\" " + arguments + "\"";
                file = "cmd.exe";
            }
            string folder = Path.Combine(Settings.Folder, "empty");
            Directory.CreateDirectory(folder);
            var info = new ProcessStartInfo(file, arguments)
            {
                UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = folder,
                RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true,
                StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8
            };
            // Use the subscription sign-in, not an API key that would be billed separately.
            foreach (string key in new[] { "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "OPENAI_API_KEY", "CODEX_API_KEY", "CURSOR_API_KEY",
                "XAI_API_KEY", "MISTRAL_API_KEY", "KIMI_API_KEY", "MOONSHOT_API_KEY" })
                info.EnvironmentVariables.Remove(key);
            info.EnvironmentVariables["VIBE_SESSION_LOGGING"] = "{\"enabled\":false}";

            using (Process process = Process.Start(info))
            using (Job job = Windows ? new Job(process) : null)
            {
                var output = new StringBuilder();
                var errors = new StringBuilder();
                process.OutputDataReceived += (s, e) => { if (e.Data != null) lock (output) output.Append(e.Data).Append('\n'); };
                process.ErrorDataReceived += (s, e) => { if (e.Data != null) lock (errors) errors.Append(e.Data).Append('\n'); };
                process.BeginOutputReadLine();
                process.BeginErrorReadLine();
                try
                {
                    byte[] bytes = new UTF8Encoding(false).GetBytes(input);
                    process.StandardInput.BaseStream.Write(bytes, 0, bytes.Length);
                    process.StandardInput.Close();
                }
                catch (IOException) { }   // it ended without reading; its exit code says why

                DateTime end = DateTime.Now.AddSeconds(seconds);
                while (!process.WaitForExit(100))
                {
                    if (!cancel.IsCancellationRequested && DateTime.Now < end) continue;
                    if (job == null || !job.Stop()) Kill(process);
                    cancel.ThrowIfCancellationRequested();
                    throw new Exception("It took longer than " + seconds + " seconds.");
                }
                if (job != null) job.Release();
                process.WaitForExit();    // the rest of the output
                string answer = output.ToString().Trim('\n', '\r');
                if (process.ExitCode == 0 && answer.Trim() != "") return answer;
                string error = errors.ToString().Trim();
                Settings.Set("last-error.txt", error);
                if (error.Length > 400) error = error.Substring(error.Length - 400);
                throw new Exception(answer.Trim() != "" ? answer : error != "" ? error : "No answer.");
            }
        }

        // The tool may have started others.
        static void Kill(Process process)
        {
            try
            {
                if (Windows)
                    using (var k = Process.Start(new ProcessStartInfo("taskkill", "/T /F /PID " + process.Id) { UseShellExecute = false, CreateNoWindow = true }))
                        k.WaitForExit(5000);
                else process.Kill();
            }
            catch (Exception) { }         // it has just ended
        }

        // Codex ends with an error for a setting it doesn't know, so name only the ones that this version has.
        static IEnumerable<string> CodexTools()
        {
            try
            {
                return Run(Find("codex"), "features list", "", 20, CancellationToken.None).Split('\n')
                    .Select(l => Regex.Match(l, @"^\S+").Value).Where(f => Regex.IsMatch(f, "^(shell_tool|unified_exec|view_image)$")).ToList();
            }
            catch (Exception) { return new string[0]; }
        }

        // Names with "cloud" run on Ollama's servers, not here.
        static IEnumerable<string> LocalModels()
        {
            string tool = Find("ollama");
            if (tool == null) return new string[0];
            try
            {
                return Run(tool, "list", "", 20, CancellationToken.None).Split('\n').Skip(1)
                    .Select(l => Regex.Match(l, @"^\S+").Value).Where(m => m != "" && !Regex.IsMatch(m, "cloud|embed")).ToList();
            }
            catch (Exception) { return new string[0]; }
        }

        /// <summary>Asks a tool which models it offers, and keeps the list for the settings window.</summary>
        public static void RefreshModels(Provider p)
        {
            var models = new List<string>();
            string tool = p.Command == "" ? null : Find(p.Command);
            if (tool == null) return;
            Func<string, string> ask = a => Run(tool, a, "", 20, CancellationToken.None);
            Func<string, IEnumerable<string>> first = text => text.Split('\n')
                .Select(l => Regex.Match(l, @"^[^A-Za-z0-9]*([a-z][A-Za-z0-9._-]*)(\s|$)").Groups[1].Value);
            try
            {
                switch (p.Id)
                {
                    case "claude": models.AddRange(new[] { "haiku", "sonnet", "opus" }); break;
                    case "codex":
                        foreach (string part in Regex.Split(ask("debug models"), "(?=\"slug\":)").Skip(1))
                            if (!Regex.IsMatch(part, "\"visibility\":\\s*\"(?!list)"))
                                models.Add(Regex.Match(part, "\"slug\":\\s*\"([^\"]+)\"").Groups[1].Value);
                        break;
                    case "antigravity": models.AddRange(first(ask("models")).Where(m => Regex.IsMatch(m, "auto|[0-9]"))); break;
                    case "gemini": models.AddRange(first(ask("--list-models")).Where(m => Regex.IsMatch(m, "auto|[0-9]"))); break;
                    case "cursor": models.AddRange(first(ask("--list-models")).Where(m => Regex.IsMatch(m, "auto|[0-9]"))); break;
                    case "grok":
                        models.AddRange(Regex.Matches(ask("models"), @"^ *[*-] +(\S+)", RegexOptions.Multiline).Cast<Match>().Select(m => m.Groups[1].Value));
                        break;
                    case "kimi":      // "models": { "<name>": { ... at the second level of the JSON
                        Match list = Regex.Match(ask("provider list --json"), "\n  \"models\": \\{(.*)\n  \\}", RegexOptions.Singleline);
                        models.AddRange(Regex.Matches(list.Groups[1].Value, "^    \"([^\"]+)\": \\{", RegexOptions.Multiline).Cast<Match>().Select(m => m.Groups[1].Value));
                        break;
                    case "ollama": models.AddRange(LocalModels()); break;
                    case "copilot":
                        models.Add("auto");
                        Match block = Regex.Match(ask("help config"), "`model`.*?\n\\s*\n", RegexOptions.Singleline);
                        models.AddRange(Regex.Matches(block.Value, "- \"([^\"]+)\"").Cast<Match>().Select(m => m.Groups[1].Value));
                        break;
                }
            }
            catch (Exception) { return; }  // keep the earlier list
            models = models.Where(m => m != "").Distinct().ToList();
            if (models.Count > 0) Settings.Set(Path.Combine("model-lists", p.Id + ".txt"), string.Join("\n", models));
        }
    }
}
