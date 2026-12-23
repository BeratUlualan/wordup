# WordUp

*[Türkçe](README.tr.md)*

Select text in any app, press a shortcut and get a better version in a small popup. WordUp uses the AI
subscription you already have, so you need no API key.

<img src="docs/popup.png" width="520" alt="The popup">

- **Seven styles:** Normal, Shorter, Formal, Friendlier, Grammar, AI prompt, which turns a rough request into a clear one for an AI assistant, and Natural, which makes AI-written text sound like a person
- **Your own styles:** save your instructions under a name and get a button for them
- **Shows what changed:** new words are highlighted and removed ones crossed out
- **Translates:** write in your own language and get the result in another
- **Try again:** Retry gives a different version, and the arrows bring back earlier ones
- **Your text stays as it is** until you paste the new version, or press **Replace** on a Mac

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
Run the same command again to **update**. Your settings stay, and if the new version doesn't run on your computer,
nothing changes. To go back to the version before an update, end the command with `| bash -s rollback`. On Windows, use:

```
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.ps1))) rollback
```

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
| AI and language, at the top | Switches to another AI or language, rewrites the text with it and remembers it |
| Normal, Shorter, Formal, Friendlier, Grammar, AI prompt, Natural | Rewrites your original text in that style. The highlighted one is on screen |
| Your own styles | The same, with your instructions. They come after the other styles. Styles that don't fit on the line are under **More** |
| Original | Unfolds your original text |
| Pencil | Changes your original text, and the AI writes a new version of it |
| Clean, Changes | **Clean** is the new text. Click it to make your final changes, without asking the AI again. **Changes** marks what is new and what was removed. A sentence that was mostly rewritten is shown whole, the old one and then the new one. Grammar starts with Changes, the other styles with Clean, until you choose otherwise |
| Retry | Gives a different version in the same style |
| Arrows | Move through all versions |
| Replace | Puts the new text in the place of the one you selected. Mac only, and [you turn it on first](#replace-the-text-directly-mac) |
| Copy text | Copies the clean text, with anything you typed, and closes the popup |
| Gear | Opens the settings |

<img src="docs/edit.png" width="520" alt="Editing the original text">

<img src="docs/changes.png" width="520" alt="The changes, marked">

Point at a button to see its keyboard shortcut. Esc closes the popup without copying.
Return copies. While you type in the text, use Cmd + Return, or Ctrl + Enter on Windows and Linux.
Drag an edge to make the popup larger. It keeps that size.

### Examples of every style

These are sample texts, and an AI's wording will differ. On the left is **Clean**, on the right the same result with **Changes**.

| Clean | Changes |
|---|---|
| **Normal**: clear and natural, in your own tone | |
| <img src="docs/styles/normal-off.png" width="400" alt="Normal, Clean"> | <img src="docs/styles/normal-on.png" width="400" alt="Normal, Changes"> |
| **Shorter**: every point in fewer words | |
| <img src="docs/styles/shorter-off.png" width="400" alt="Shorter, Clean"> | <img src="docs/styles/shorter-on.png" width="400" alt="Shorter, Changes"> |
| **Formal**: more professional | |
| <img src="docs/styles/formal-off.png" width="400" alt="Formal, Clean"> | <img src="docs/styles/formal-on.png" width="400" alt="Formal, Changes"> |
| **Friendlier**: warmer, still fine for work | |
| <img src="docs/styles/friendly-off.png" width="400" alt="Friendlier, Clean"> | <img src="docs/styles/friendly-on.png" width="400" alt="Friendlier, Changes"> |
| **Grammar**: fixes mistakes only | |
| <img src="docs/styles/grammar-off.png" width="400" alt="Grammar, Clean"> | <img src="docs/styles/grammar-on.png" width="400" alt="Grammar, Changes"> |
| **AI prompt**: turns a rough request into a clear one | |
| <img src="docs/styles/prompt-off.png" width="400" alt="AI prompt, Clean"> | <img src="docs/styles/prompt-on.png" width="400" alt="AI prompt, Changes"> |
| **Natural**: less like AI, with plain words and no stock phrases | |
| <img src="docs/styles/natural-off.png" width="400" alt="Natural, Clean"> | <img src="docs/styles/natural-on.png" width="400" alt="Natural, Changes"> |

**Natural** is for text that reads well. It isn't made to get past AI detectors, and it is told not to add opinions, stories or mistakes.

**Translation:** two languages can't be compared, so **Changes** is off.

<img src="docs/styles/translate.png" width="400" alt="A translation from Turkish to English">

### AI can make mistakes

A rewrite can change a detail, leave something out or sound sure about something wrong. Read it before you send it.
**Changes** shows quickly what is different. Take extra care with names, numbers, dates and translations.

## Settings

<img src="docs/settings.png" width="480" alt="The settings window"> 

| Setting | What it does | Tip |
|---|---|---|
| **AI subscription** | The AI that rewrites your text. "Not connected" means that its tool isn't installed yet | Choose one and press **Save and sign in** |
| **Model** | Which of that AI's models to use. Each AI keeps its own choice | Default lets the AI decide. A smaller model is often faster |
| **Your own command** | Used only when the AI is "Other". The command gets the text on standard input and prints the answer | For programs that WordUp doesn't list |
| **First rewrite** | The style you get when you press the shortcut | Pick **AI prompt** if you mostly write to an AI assistant |
| **Write in** | The language of the result. If your text is in another language, it is translated | "Same as the original" never translates, and neither does the Grammar style |
| **How to rewrite in** | The instructions. The first choice is shared by Normal, Shorter, Formal, Friendlier and Natural | Add your own rules, such as "Use British spelling" or "Never use exclamation marks" |
| **Show a Replace button** | Adds **Replace** to the popup. Mac only | It needs a permission, [see below](#replace-the-text-directly-mac) |

**Save** keeps your changes. The text on screen stays as it is, so press **Retry** to see the difference.
**Save and sign in** also opens the sign-in for the chosen AI. **Cancel** changes nothing.

**To make your own style,** choose **New style...** under **How to rewrite in**, give it a name such as "Executive summary",
and write what the AI should do. You can have eight. A style of your own replaces the shared instructions, so include
everything it needs. It can also be your **First rewrite**.

## Replace the text directly (Mac)

**Replace** puts the new text where the old one was, so you don't have to paste it. It is off until you turn it on:

1. In the settings, tick **Show a Replace button** and press **Save**.
2. macOS asks for a permission. Open **System Settings > Privacy & Security > Accessibility** and turn on **WordUp Replace**.
   This is not the **Accessibility** page in the sidebar, which has VoiceOver and Zoom.
3. Select text, press Ctrl + Option + Cmd + R, then press **Replace** or Cmd + P.

This command opens the right page:

```
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
```

- **It checks first.** If the same text is no longer selected, your text isn't touched. The new text is copied, and WordUp tells you why.
- **To undo,** press Cmd + Z in the app.
- **Your clipboard** then holds the new text, as after Copy text.
- **No button?** It isn't there when you use the shortcut for copied text, since nothing is selected then.
- **WordUp Replace isn't in the list?** Press **+** below the list, then Cmd + Shift + G, and enter `~/.wordup/WordUp Replace.app`.
- **Asked again after an update?** That happens when the update changes this part of WordUp. Turn it on again.

On a work computer, your company may block this permission. Copy text works without it.

## Which subscriptions work

Each AI is reached through its maker's own free command-line tool, which the installer offers to install.

| Subscription | Tool |
|---|---|
| ChatGPT | Codex |
| Claude (paid plans) | Claude Code |
| Google AI (Gemini) | Antigravity |
| Gemini Code Assist (company license) | Gemini CLI. Install [Node.js](https://nodejs.org) 20 or newer first |
| GitHub Copilot | Copilot CLI |
| Cursor | Cursor CLI |
| Grok (SuperGrok, X Premium+) | Grok Build |
| Kimi | Kimi Code |
| Mistral (Vibe, formerly Le Chat) | Vibe |
| None: a model on your own computer | Ollama, see below |
| Anything else | a command of your own |

**DeepSeek** has no subscription to sign in with. Its API is paid per use and needs a key, which WordUp doesn't handle.
You can run one of its smaller open models on your own computer instead, such as `deepseek-r1:8b`.

Rewrites count toward your plan's usage limits, and each maker's terms apply.

## Use a model on your own computer

A local model is free, works without internet, and your text never leaves your computer. The rewrites are usually not as
good as those of a large online AI, and the speed depends on your computer. WordUp uses [Ollama](https://ollama.com),
a free app that downloads and runs open models.

1. In the settings, choose **Local model (Ollama)** and press **Save and sign in**. There is no account. A terminal
   window offers to install Ollama and then to download a first model.
2. Press **Retry** or your shortcut. The first rewrite is slow, because the model has to load. It then stays ready for 30 minutes.

To try other models, download them in a terminal and pick one under **Model** in the settings:

```
ollama pull gemma4:12b
```

| Your computer's memory | Try | Download |
|---|---|---|
| 8 GB | `qwen3.5:4b` | 3 to 4 GB |
| 16 GB | `gemma4` | 7 to 10 GB |
| 24 GB or more | `gemma4:12b` | 8 GB |

As a rule, pick a model whose download is at most about half of your memory. `ollama list` shows what you have, and
`ollama rm <name>` deletes one. WordUp leaves out names with "cloud", since those run on Ollama's servers.

**Another program, such as LM Studio or llama.cpp?** Choose **Other (your own command)** and type a command that reads the
text from standard input and prints only the answer.

## Privacy

The text you rewrite goes to the AI you chose and nowhere else. With a local model, it stays on your computer. WordUp has no server and collects nothing. The tools of Grok and Kimi keep a history of their own on your computer (`~/.grok/sessions`, `~/.kimi-code`).
It never sees your password. Follow your company's rules before you use it on confidential text.

The AIs run without their tools, so text that you select can't make them read your files or run commands.
[A test](tests/ai-tools.sh) checks this every week with the real programs of ChatGPT, Claude, Gemini Code Assist, Grok, Kimi and
Mistral. Antigravity, Copilot and Cursor are started with their own safe settings, but can't be tested this way.
**Your own command** has no such limits: it can do anything that you can do on your computer.

**Replace** is the only part with the Mac's Accessibility permission. It presses Cmd + C and Cmd + V, and only when you press Replace.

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
