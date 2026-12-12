# CyberPunk++ for VS Code

A neon cyberpunk color theme plus a full file icon theme, part of the CyberPunk++ set (Windows Terminal, iTerm2, Oh My Posh, zsh).

## What's included

- **CyberPunk++** color theme: editor, workbench UI, and an integrated terminal whose 16 ANSI colors are identical to the Windows Terminal and iTerm2 schemes.
- **CyberPunk++ Icons** icon theme: 656 Catppuccin icons recolored with the CyberPunk++ palette, covering 700+ file extensions, 1,000+ file names, and 400+ folder names.

## Enable

1. **Preferences: Color Theme** → `CyberPunk++`
2. **Preferences: File Icon Theme** → `CyberPunk++ Icons`

Or in `settings.json`:

```json
"workbench.colorTheme": "CyberPunk++",
"workbench.iconTheme": "cyberpunkplusplus-icons"
```

## Install from source

```bash
npx @vscode/vsce package
code --install-extension cyberpunkplusplus-1.0.0.vsix
```

## Credits

File icons are derived from [Catppuccin Icons for VSCode](https://github.com/catppuccin/vscode-icons) (MIT). See `THIRD_PARTY_NOTICES.md`.
