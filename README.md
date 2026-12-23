# WordUp

*[Türkçe](README.tr.md)*

Select text in any app, press a shortcut and get a better version in a small popup. WordUp uses the AI
subscription you already have, so you need no API key.

![The popup on Linux](docs/popup.png)

- **Six styles:** Normal, Shorter, Formal, Friendlier, Grammar, and AI prompt, which turns a rough request into a clear one for an AI assistant
- **Translates:** write in your own language and get the result in another
- **Try again:** Retry gives a different version, and the arrows bring back earlier ones
- **Your text stays as it is** until you paste the new version

## Install

**macOS** and **Linux** (Ubuntu, Pardus and other Debian-based desktops), in a terminal:

```
curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash
```

**Windows 10 and 11**, in PowerShell:

```
irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1 | iex
```

The installer asks which AI you use, helps you sign in through your browser and tests a rewrite.
Run the same command again to **update**. Your settings stay.

## Use

| | Selected text | Text you last copied |
|---|---|---|
| macOS | Ctrl + Option + Cmd + R, or right-click > Services > WordUp | Ctrl + Option + Cmd + C |
| Windows | Ctrl + Alt + Shift + R | Ctrl + Alt + Shift + C |
| Linux | Ctrl + Alt + R | Ctrl + Alt + C |

Use the second one in apps that ignore the first. The gear in the popup changes the AI, model, language and style.

On Linux, the shortcuts are set for you on GNOME, Cinnamon and Xfce. On other desktops, the installer
prints two commands to add in your keyboard settings.

## Which subscriptions work

Each AI is reached through its maker's own free command-line tool, which the installer offers to install.

| Subscription | Tool |
|---|---|
| ChatGPT | Codex |
| Claude (paid plans) | Claude Code |
| Google AI (Gemini) | Antigravity |
| Gemini Code Assist (company license) | Gemini CLI |
| GitHub Copilot | Copilot CLI |
| Cursor | Cursor CLI |
| Anything else | a command of your own, such as `ollama run llama3.2` |

Rewrites count toward your plan's usage limits, and each maker's terms apply.

## Privacy

The text you rewrite goes to the AI you chose and nowhere else. WordUp has no server and collects nothing.
It never sees your password. Follow your company's rules before you use it on confidential text.

## Remove

macOS and Linux:

```
curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash -s uninstall
```

Windows:

```
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1))) uninstall
```

## Status

macOS is in daily use. The Windows and Linux versions are new, so please report what doesn't work.

[How the code is organised](docs/ARCHITECTURE.md)

WordUp is not connected to the vocabulary app of the same name, or to any of the AI makers.
