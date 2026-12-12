<p align="center">
  <img src="docs/images/banner.png" alt="CyberPunk++" width="100%">
</p>

<p align="center">
  <a href="https://github.com/mgmourad/cyberpunkplusplus/actions/workflows/ci.yml"><img src="https://github.com/mgmourad/cyberpunkplusplus/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-b026ff" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Windows%20Terminal-supported-05d9e8" alt="Windows Terminal">
  <img src="https://img.shields.io/badge/Oh%20My%20Posh-supported-ff2a6d" alt="Oh My Posh">
  <img src="https://img.shields.io/badge/zsh%20%2F%20oh--my--zsh-supported-00fbac" alt="zsh">
  <img src="https://img.shields.io/badge/iTerm2-supported-ffc529" alt="iTerm2">
  <img src="https://img.shields.io/badge/VS%20Code-supported-00bfff" alt="VS Code">
</p>

**CyberPunk++** is one neon palette applied consistently across every tool in a cross-platform terminal workflow: a Windows Terminal color scheme, an information-dense Oh My Posh prompt, a native oh-my-zsh port of that prompt, a matching iTerm2 scheme, and a VS Code theme with recolored file icons. Every surface is generated from, or tested against, a single source of truth, so the same `#FF7092` is the same red on Windows, macOS, and in your editor.

<!--
  Screenshots: add these files to docs/images/ and uncomment the gallery below.
  windows-terminal.png  iterm2-zsh.png  git-graph.png  vscode.png
-->
<!--
## 📸 Gallery

| Windows Terminal + Oh My Posh | iTerm2 + zsh |
|---|---|
| ![Windows Terminal](docs/images/windows-terminal.png) | ![iTerm2](docs/images/iterm2-zsh.png) |

| Full palette in real output | VS Code |
|---|---|
| ![git graph](docs/images/git-graph.png) | ![VS Code](docs/images/vscode.png) |
-->

## ✨ What's in the box

| Component | Path | What it gives you |
|---|---|---|
| Windows installer | [`Install-CyberPunkPlusPlus.ps1`](Install-CyberPunkPlusPlus.ps1) | Installs the prompt and applies the Windows Terminal scheme, with backups, dry runs, and rollback |
| Oh My Posh theme | [`theme/cyberpunkplusplus.omp.json`](theme/cyberpunkplusplus.omp.json) | Two-line HUD prompt for PowerShell (and any shell Oh My Posh supports) |
| Windows Terminal scheme | [`terminal/cyberpunkplusplus.scheme.json`](terminal/cyberpunkplusplus.scheme.json) | The palette's single source of truth |
| zsh theme | [`zsh/cyberpunkplusplus.zsh-theme`](zsh/cyberpunkplusplus.zsh-theme) | Native oh-my-zsh port of the prompt, pure zsh, no external binary |
| iTerm2 scheme | [`iterm2/CyberPunk++.itermcolors`](iterm2/CyberPunk++.itermcolors) | Exact sRGB match of the Windows Terminal scheme |
| VS Code extension | [`vscode/`](vscode) | Color theme plus **CyberPunk++ Icons** (656 recolored Catppuccin icons) |
| VS Code, managed devices | [`vscode/settings-snippet/`](vscode/settings-snippet) | The full theme as user settings, for machines where extensions are allow-listed |
| Color tour | [`tools/Invoke-ColorTour.ps1`](tools/Invoke-ColorTour.ps1) | Runs real PowerShell and git commands that light up every palette slot |

## 🎨 Palette

<p align="center"><img src="docs/images/palette.png" alt="CyberPunk++ palette" width="100%"></p>

The first two rows are the 16 ANSI colors shared by Windows Terminal, iTerm2, and the VS Code integrated terminal. The last row holds the scheme's background, foreground, cursor, and selection colors, followed by the four truecolor accents used by the prompt chips.

## 🧬 The prompt

```
╭─◢ OS ◤ ⚡ ROOT ◤ user@host ◤ path ◤ git ◤──────────────◢ exec time ◤◢ status ◤◢ CPU RAM ◤◢ battery ◤◢ date time ◤
╰─❯❯
```

| Segment | Details |
|---|---|
| OS icon | Windows, macOS, or the Linux distribution logo |
| Admin / root | A yellow `ROOT` chip appears only in an elevated session |
| User and host | Turns orange and adds an `SSH` tag in remote sessions |
| Path | Agnoster-style, collapsed to the last four folders |
| Git | Upstream host icon (GitHub, Azure DevOps, GitLab, Bitbucket), branch, ahead/behind, working and staged changes, stash count, rebase/merge/cherry-pick state. Cyan when clean, yellow when dirty, pink when ahead or behind, orange when diverged |
| Execution time | Duration of the last command (`734ms`, `1.834s`, `3m 2.1s`) |
| Status | Green `OK`, or pink `ERR <code>`; the `❯❯` arrow follows the same color |
| CPU and RAM | CPU is the average since the previous prompt; the chip turns pink above 85% RAM |
| Battery | Hidden on desktops; green when charging, yellow below 50%, pink below 20% |
| Date and time | Configurable format |

## 🚀 Installation

### Prerequisites

- A [Nerd Font](https://www.nerdfonts.com) set as your terminal font (the Windows installer can install MesloLGM Nerd Font for you)
- **Windows:** Windows Terminal and [Oh My Posh](https://ohmyposh.dev) (the installer offers to install it with winget)
- **macOS / Linux:** zsh 5.7+, [oh-my-zsh](https://ohmyz.sh), and a truecolor terminal

### 🪟 Windows Terminal + Oh My Posh

```powershell
git clone https://github.com/mgmourad/cyberpunkplusplus.git
cd cyberpunkplusplus
.\Install-CyberPunkPlusPlus.ps1
```

The installer asks before each change, then tells you to open a new terminal tab. What it does:

1. Checks prerequisites and offers to install Oh My Posh and a Nerd Font if missing.
2. Copies the theme to `$HOME\.config\ohmyposh\`, a location Oh My Posh upgrades never touch.
3. Adds a managed block to your PowerShell profile. Re-running the installer updates that block instead of duplicating it, and any older `oh-my-posh init` lines are commented out so only one prompt loads. It can configure both Windows PowerShell 5.1 and PowerShell 7 profiles.
4. Adds the **CyberPunk++** scheme to Windows Terminal's `settings.json` and sets it as the default. It detects profiles that override the default scheme and offers to switch them too.

Every file it changes is backed up first as `<file>.cyberpunk-<timestamp>.bak`. `settings.json` is re-read and verified after writing, and restored from the backup automatically if verification fails.

| Switch | Effect |
|---|---|
| `-WhatIf` | Preview every change without writing anything |
| `-Yes` | Accept every prompt (unattended install) |
| `-SkipTheme` | Leave PowerShell profiles alone |
| `-SkipColorScheme` | Leave Windows Terminal alone |
| `-ProfilePath`, `-TerminalSettingsPath` | Target specific files instead of auto-detection |

> **Downloaded as a ZIP?** Run `Unblock-File .\Install-CyberPunkPlusPlus.ps1` first.

### 🍎 macOS / Linux: zsh

```zsh
cp zsh/cyberpunkplusplus.zsh-theme "$ZSH_CUSTOM/themes/"
```

Set `ZSH_THEME="cyberpunkplusplus"` in `~/.zshrc`, then run `exec zsh`.

Optional settings, placed in `~/.zshrc` **before** `source $ZSH/oh-my-zsh.sh`:

```zsh
CP_PATH_MAX_DEPTH=3            # folders shown before collapsing (default 4)
CP_TIME_FORMAT='%H:%M:%S'      # strftime format for the clock chip
CP_RAM_ALERT=90                # RAM % that turns the sysinfo chip pink (default 85)
CP_BATTERY_CACHE=60            # seconds between battery probes
CP_RIGHT_MARGIN=1              # spare columns at the right edge
CP_SET_TITLE=false             # leave the window title to oh-my-zsh
```

<details>
<summary><b>How the zsh port works</b></summary>

- **One git call per prompt:** `git status --porcelain=v2 --branch` is parsed in pure zsh, plus cheap lookups for stash count and remote host.
- **CPU and RAM:** `/proc/stat` deltas and `MemAvailable` on Linux; `ps` and `vm_stat` on macOS. Battery comes from `pmset` or `/sys/class/power_supply` and is cached.
- **Right-aligned first line:** zsh's `RPROMPT` only attaches to the last prompt line, so the theme measures both sides and draws the filler itself, re-flowing on window resize.
- **Narrow terminals:** right-side chips drop in priority order (battery, sysinfo, clock, exec time, status), and the path collapses one folder at a time, down to just the current folder, until the line fits.
- **Any locale:** glyphs are stored as UTF-8 byte escapes, so the theme still loads in a non-UTF-8 locale such as `LANG=C` on a remote server.
- **Injection-safe:** dynamic content is rendered into a variable and referenced as `PROMPT='${CP_PROMPT}'`, with `%` escaped, so a branch named `$(rm -rf ~)` can never execute under `prompt_subst`.
- **Accurate exit codes:** the theme's `precmd` hook runs first, before any plugin can overwrite `$?`.

</details>

### 🖥️ iTerm2

Double-click [`iterm2/CyberPunk++.itermcolors`](iterm2/CyberPunk++.itermcolors), then choose **CyberPunk++** in **Settings → Profiles → Colors → Color Presets**. Colors are stored in sRGB, so they render exactly like Windows Terminal instead of shifting through a calibrated color space.

### 🧩 VS Code

Download the `.vsix` from the [latest release](https://github.com/mgmourad/cyberpunkplusplus/releases/latest), or build it yourself:

```bash
cd vscode
npx @vscode/vsce package
code --install-extension cyberpunkplusplus-1.0.0.vsix
```

Then select **CyberPunk++** in *Preferences: Color Theme* and, optionally, **CyberPunk++ Icons** in *Preferences: File Icon Theme*. The two are independent: installing the extension never changes your current icon theme, so it works alongside Catppuccin Icons or any other icon pack you already use.

| Area | Coverage |
|---|---|
| Integrated terminal | Identical ANSI colors to Windows Terminal and iTerm2 |
| Workbench | 248 UI colors; neon pink focus accents, and a purple status bar matching the prompt's path chip |
| Syntax | 32 TextMate rules and 25 semantic token rules: purple keywords, green strings, blue functions and cmdlets, cyan variables, yellow numbers |
| Readability | Comments at 4.8:1 contrast (WCAG AA); selections are translucent so code stays visible |

### 🔒 VS Code on managed devices

Corporate machines often allow-list extensions, so installing a `.vsix` is blocked. The theme doesn't need to run any code, so it also ships as plain user settings:

1. Back up `%APPDATA%\Code\User\settings.json` (macOS: `~/Library/Application Support/Code/User/settings.json`).
2. Open **Preferences: Open User Settings (JSON)**.
3. Remove your existing `workbench.colorTheme` line.
4. Paste the four keys from [`cyberpunkplusplus.settings.jsonc`](vscode/settings-snippet/cyberpunkplusplus.settings.jsonc) inside the top-level braces, mind the comma where the paste meets your existing settings, and save.

The overrides are scoped to VS Code's built-in **Default Dark Modern** theme, so switching to any other theme turns CyberPunk++ off cleanly and switching back restores it. If you already have `workbench.colorCustomizations` or `editor.tokenColorCustomizations`, merge them into the pasted keys: VS Code only reads the last occurrence of a duplicated key.

## 🧪 See every color in real output

```powershell
.\tools\Invoke-ColorTour.ps1              # PowerShell 7.2+, git
.\tools\Invoke-ColorTour.ps1 -KeepSandbox # keep the throwaway repo to explore
```

The tour builds a disposable sandbox in `%TEMP%` and runs genuine commands against it: directory listings, tables, warning/verbose/debug streams, errors, `Select-String`, a progress bar, and a git repository with a twelve-branch octopus merge whose graph cycles through every lane color. Nothing outside the sandbox is touched, and it's deleted when the tour ends.

## 🛠️ Troubleshooting

<details>
<summary><b>Icons show as boxes or question marks</b></summary>

The terminal isn't using a Nerd Font. Set one in your terminal profile, and separately in VS Code with `"terminal.integrated.fontFamily"`, since the integrated terminal doesn't inherit Windows Terminal's font.
</details>

<details>
<summary><b>The CPU chip always shows 0 on Windows</b></summary>

Oh My Posh's CPU properties are Unix load averages, which are empty on Windows. The installer's profile block feeds a real CPU percentage through `$env:POSH_CPU` using a single `PerformanceCounter`. Check that the block is loaded with `Get-Alias Set-PoshContext`. PowerShell 5.1 and 7 use different profile files, so the block must be in the one your terminal launches. If startup warns about performance counters, run `lodctr /R` as administrator.
</details>

<details>
<summary><b>zsh: the clock chip wraps onto its own line</b></summary>

Fixed in the current theme. Older versions stripped `%`-codes before expanding the prompt, so the `%b` (month) and `%S` (seconds) inside the clock's strftime format were mistaken for bold and standout codes and undercounted by five columns. The fix expands the prompt first and then strips color sequences, and [`tests/zsh-prompt-width.zsh`](tests/zsh-prompt-width.zsh) guards against regressions in CI. If you still see wrapping, raise `CP_RIGHT_MARGIN` by one or two: some platforms count Nerd Font glyph widths differently.
</details>

<details>
<summary><b>zsh: <code>character not in range</code> when the theme loads</b></summary>

Older versions wrote glyphs as `\u` escapes, which zsh only accepts in a UTF-8 locale, so the theme failed to load on machines with `LANG=C`. Update to the current theme. For correct icon widths, also use a UTF-8 locale (for example `export LANG=en_US.UTF-8`).
</details>

<details>
<summary><b>zsh: <code>command not found: ^M</code></b></summary>

The theme was checked out with Windows line endings. This repo's `.gitattributes` pins `*.zsh-theme` to LF; re-clone, or run `dos2unix` on the file.
</details>

<details>
<summary><b>Profiles don't load: "running scripts is disabled"</b></summary>

The execution policy is `Restricted`. The installer offers to set `RemoteSigned` for the current user; if Group Policy enforces the policy, ask your administrator.
</details>

<details>
<summary><b>Comments in settings.json disappeared</b></summary>

PowerShell's JSON round trip drops comments. The installer warns about this, and your original file is kept as `settings.json.cyberpunk-<timestamp>.bak`.
</details>

## 🗑️ Uninstall

**Windows:** delete the block between `# >>> CyberPunk++` and `# <<< CyberPunk++ <<<` in your profile (`notepad $PROFILE`), pick another color scheme in Windows Terminal (or restore `settings.json` from its `.bak`), and delete `$HOME\.config\ohmyposh\cyberpunkplusplus.omp.json`.

**zsh:** change `ZSH_THEME` in `~/.zshrc` and delete the theme from `$ZSH_CUSTOM/themes/`.

**VS Code:** uninstall the extension, or remove the four pasted keys from `settings.json`.

## 🏗️ Project structure and CI

```
.
├── Install-CyberPunkPlusPlus.ps1      Windows installer
├── terminal/                          Windows Terminal scheme (source of truth)
├── theme/                             Oh My Posh theme
├── zsh/                               oh-my-zsh theme
├── iterm2/                            iTerm2 scheme
├── vscode/
│   ├── themes/                        generated color theme
│   ├── icons/                         recolored icon theme
│   ├── settings-snippet/              generated managed-device variant
│   └── tools/build.py                 generator
├── tools/Invoke-ColorTour.ps1         palette demo
├── tests/                             zsh prompt regression test
└── docs/                              README images and their generator
```

The VS Code color theme and settings snippet are generated from `terminal/cyberpunkplusplus.scheme.json`. After changing the palette, run `python3 vscode/tools/build.py` and commit the result.

[CI](.github/workflows/ci.yml) runs on every push and pull request:

- Validates every JSON, JSONC, and plist file.
- Verifies that the iTerm2 scheme and the VS Code terminal colors match the Windows Terminal scheme exactly.
- Fails if the generated VS Code files are out of date, or if any icon reference is broken.
- Syntax-checks the zsh theme, runs the prompt-width regression test at widths from 80 to 220 columns, and checks that the theme loads under a non-UTF-8 locale.
- Runs PSScriptAnalyzer, then exercises the installer against mock files in **both** Windows PowerShell 5.1 and PowerShell 7: a `-WhatIf` run must change nothing, a real run must apply the scheme and profile block, and a second run must not duplicate anything.
- Packages the VS Code extension.

Pushing a `v*` tag triggers the [release workflow](.github/workflows/release.yml), which attaches the `.vsix` and a theme bundle to a GitHub release.

## 🙏 Credits

- File icons are derived from [Catppuccin Icons for VSCode](https://github.com/catppuccin/vscode-icons) (MIT), recolored with the CyberPunk++ palette. See [`vscode/THIRD_PARTY_NOTICES.md`](vscode/THIRD_PARTY_NOTICES.md).
- Prompt engine: [Oh My Posh](https://ohmyposh.dev) by Jan De Dobbeleer.
- Glyphs: [Nerd Fonts](https://www.nerdfonts.com).

## 📄 License

[MIT](LICENSE) © Mohammed Mourad
