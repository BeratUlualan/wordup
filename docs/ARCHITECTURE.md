# How WordUp is put together

```
shared/     what every platform uses: AIs, styles, prompts, languages (plain text)
unix/       the logic for macOS and Linux (bash)
  wordup.sh   the one command that menus and shortcuts run
  lib/        providers, models, styles, rewrite, connect, popup
  limit.pl    runs an AI and stops it, with everything it started
macos/      windows (JavaScript for Automation), Services menu items, installer part
linux/      windows (Python and GTK 3), shortcuts, installer part
windows/    the Windows app (C#, built on the person's computer by the compiler in Windows)
tests/      tests for each platform, run by .github/workflows/test.yml
  ai-tools.sh  checks with the real programs that the AIs can't use their tools (weekly, ai-tools.yml)
```

## Where things go when installed

| | macOS and Linux | Windows |
|---|---|---|
| Settings | `~/.wordup/` | `%LOCALAPPDATA%\WordUp\` |
| Program | `~/.wordup/app/` | `%LOCALAPPDATA%\WordUp\app\` |

An update puts the new version together in `app.new`, tries it, and only then replaces `app`. The version before it stays
in `app.old`, for `rollback`. The settings are small text files with the same names everywhere:
`provider.txt`, `models/<id>.txt`, `language.txt`, `first-style.txt`, `style.txt`, `custom.txt`,
`changes.txt`, `changes-grammar.txt`, `original.txt`, `size.txt` (how the popup looks), `replace.txt`, `styles.tsv` (your own styles) and `styles/my-<n>.txt` (their instructions).

## Common changes

- **Change a prompt:** edit the text files in `shared/`. No code changes.
- **Add a language:** add a line to `shared/languages.txt`.
- **Add a style:** add a line to `shared/styles.tsv` and a file in `shared/styles/`. Then add its id to
  `instructions` in `unix/lib/styles.sh` and a width in `macos/window.js`.
- **Change how texts are compared:** it is written three times, in `macos/window.js`, `linux/changes.py` and
  `windows/src/Changes.cs`. `tests/changes.tsv` holds examples that all three must pass.
- **Make a release:** change `VERSION`, push, then `git tag v<version> && git push origin v<version>`. `release.yml` tests it
  and publishes the files with their SHA-256 checksums. The web installers take the latest release, or `main` before the first one.
- **Add an AI:** add a line to `shared/providers.tsv`. Then say how to run it without letting it use tools:
  `ask` in `unix/lib/providers.sh` and `Arguments` in `windows/src/Tools.cs`. List its models in
  `unix/lib/models.sh` and `RefreshModels`.
- **Change the pencil:** it is `shared/icons/pencil.pdf` on macOS and `pencil-symbolic.svg` on Linux and Windows.
- **Add a platform for macOS or Linux code:** make a folder with a `platform.sh` that defines `read_selection`,
  `read_clipboard`, `write_clipboard`, `ui`, `plain_dialog` and `open_connect`, and an `install.sh` that defines
  `platform_check`, `platform_migrate`, `platform_install`, `platform_uninstall` and `platform_done`.

## What `ui` is asked and answers

`macos/window.js` and `linux/window.py` take the same arguments and print the same answers.

| Arguments | Answer |
|---|---|
| `busy <message>` | `Close` if cancelled. Otherwise it is ended from outside |
| `error <AI name> <text>` | `Retry`, `Connect`, `Settings` or `Close` |
| `result <AI name> <n> <style> <original> <text> ...` | a word and the version on screen, such as `Copy 2`. The word is `Copy`, `Retry`, `Edit`, `Settings`, `Close` or a style |
| | If the person typed in version n, its new text is in `$WORDUP_TMP/text-<n>`. The AIs in its menu come from `connected.txt` |
| `edit <file> <text>` | `Saved`, with the new text in the file, or `Close` |
| `settings <folder> <id\|name\|installed> ...` | `Saved`, `Connect` or `Close` |

## Safety rules to keep

- WordUp never handles passwords or tokens. Signing in happens in each maker's own tool.
- The AI tools run in an empty folder with their own tools off or read-only.
- The selected text is always presented as material to rewrite, never as instructions (`shared/rules.txt`).
- Replace is off until it is turned on, only its own helper app has the Accessibility permission (`macos/replace.js`), and it
  pastes only after it has checked that the same text is still selected.
- On Windows, the selection is read with Ctrl+Insert. Ctrl+C would stop a program in a terminal.
