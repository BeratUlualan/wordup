# WordUp

*[Türkçe](README.tr.md)*

Select text in any app, press a shortcut and get a better version in a small popup. WordUp uses the AI
subscription you already have, so you need no API key.

<img src="docs/popup.png" width="520" alt="The popup">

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
| macOS | Ctrl + Option + Cmd + R | Ctrl + Option + Cmd + C |
| Windows | Ctrl + Alt + Shift + R | Ctrl + Alt + Shift + C |
| Linux | Ctrl + Alt + R | Ctrl + Alt + C |

Use the second one in apps that ignore the first. The gear in the popup changes the AI, model, language and style.

On Linux, the shortcuts are set for you on GNOME, Cinnamon and Xfce. On other desktops, the installer
prints two commands to add in your keyboard settings.

## The popup

| Button | What it does |
|---|---|
| Normal, Shorter, Formal, Friendlier, Grammar, AI prompt | Rewrites your original text in that style. The highlighted one is on screen |
| Pencil | Changes your original text, then rewrites it |
| Retry | Gives a different version in the same style |
| Arrows | Move through all versions |
| Copy | Copies the version on screen and closes the popup |
| Gear | Opens the settings |

<img src="docs/edit.png" width="520" alt="Editing the original text">

Point at a button to see its keyboard shortcut. Esc closes the popup without copying.

## Settings

<img src="docs/settings.png" width="480" alt="The settings window"> 

| Setting | What it does | Tip |
|---|---|---|
| **AI subscription** | The AI that rewrites your text. "Not connected" means that its tool isn't installed yet | Choose one and press **Save and sign in** |
| **Model** | Which of that AI's models to use. Each AI keeps its own choice | Default lets the AI decide. A smaller model is often faster |
| **Your own command** | Used only when the AI is "Other". The command gets the text on standard input and prints the answer | `ollama run llama3.2` uses a model on your own computer |
| **First rewrite** | The style you get when you press the shortcut | Pick **AI prompt** if you mostly write to an AI assistant |
| **Write in** | The language of the result. If your text is in another language, it is translated | "Same as the original" never translates, and neither does the Grammar style |
| **How to rewrite** | The basic instructions for Normal, Shorter, Formal and Friendlier | Add your own rules, such as "Use British spelling" or "Never use exclamation marks" |

**Save** keeps your changes. The text on screen stays as it is, so press **Retry** to see the difference.
**Save and sign in** also opens the sign-in for the chosen AI. **Cancel** changes nothing.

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
