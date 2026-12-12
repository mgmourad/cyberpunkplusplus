#!/usr/bin/env python3
"""
Generates the CyberPunk++ VS Code extension assets from the repo's single source of truth.

  1. Color theme  : built from terminal/cyberpunkplusplus.scheme.json (the Windows Terminal scheme),
                    so the integrated terminal is a 1:1 copy and the editor uses the same palette.
  2. Icon theme   : Catppuccin's "css-variables" SVGs recolored with the CyberPunk++ palette,
                    plus Catppuccin's compiled file/folder associations.

Usage (from the repo root):
    python3 vscode/tools/build.py \
        --catppuccin-icons <catppuccin/vscode-icons>/icons/css-variables \
        --catppuccin-manifest <compiled icon theme json>

Run with no arguments to rebuild only the color theme.
"""
import argparse
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VSCODE = ROOT / 'vscode'
SCHEME = json.loads((ROOT / 'terminal' / 'cyberpunkplusplus.scheme.json').read_text(encoding='utf-8'))

# ------------------------------------------------------------------ palette
P = {k: v.upper() for k, v in SCHEME.items() if k != 'name'}
NEON = {                      # accents shared with the Oh My Posh / zsh prompt chips
    'pink':   '#FF2A6D',
    'purple': '#B026FF',
    'cyan':   '#05D9E8',
    'chrome': '#D1F7FF',
}
DERIVED = {                   # shades derived from the scheme for UI surfaces
    'muted':      '#9D78BA',  # comments / muted icons: 4.8:1 on the background (WCAG AA)
    'lineNumber': '#7D689E',
    'deep':       '#120E20',  # activity bar, title bar
    'sunken':     '#161226',  # side bar, panels, inactive tabs
    'raised':     '#221B3A',  # widgets, dropdowns, hovers
    'line':       '#2A2245',  # current line
    'border':     '#2E2550',
    'inputBorder': '#3A2E5E',
}
BG, FG = P['background'], P['foreground']


def a(hex_color, alpha):
    """Append a 2-digit alpha channel to #RRGGBB."""
    return f'{hex_color}{alpha:02X}'


# ------------------------------------------------------------------ color theme
def color_theme():
    D = DERIVED
    colors = {
        # ---- base
        'focusBorder': NEON['pink'],
        'foreground': FG,
        'descriptionForeground': D['muted'],
        'errorForeground': P['red'],
        'icon.foreground': P['cyan'],
        'selection.background': a(P['selectionBackground'], 0x60),
        'widget.shadow': a('#000000', 0x80),
        'textLink.foreground': P['blue'],
        'textLink.activeForeground': P['brightBlue'],
        'textPreformat.foreground': P['green'],
        'textBlockQuote.background': D['sunken'],
        'textBlockQuote.border': P['purple'],
        'textCodeBlock.background': D['sunken'],
        'textSeparator.foreground': D['border'],
        'sash.hoverBorder': NEON['pink'],
        'scrollbar.shadow': a('#000000', 0x60),
        'scrollbarSlider.background': a(P['brightBlack'], 0x40),
        'scrollbarSlider.hoverBackground': a(P['brightBlack'], 0x70),
        'scrollbarSlider.activeBackground': a(P['purple'], 0x80),
        'progressBar.background': NEON['pink'],

        # ---- buttons / inputs / dropdowns
        'button.background': NEON['pink'],
        'button.foreground': BG,
        'button.hoverBackground': P['brightRed'],
        'button.secondaryBackground': D['raised'],
        'button.secondaryForeground': FG,
        'button.secondaryHoverBackground': D['border'],
        'checkbox.background': D['sunken'],
        'checkbox.border': D['inputBorder'],
        'checkbox.foreground': P['brightGreen'],
        'dropdown.background': D['raised'],
        'dropdown.border': D['inputBorder'],
        'dropdown.foreground': FG,
        'input.background': D['sunken'],
        'input.border': D['inputBorder'],
        'input.foreground': FG,
        'input.placeholderForeground': D['lineNumber'],
        'inputOption.activeBorder': P['cyan'],
        'inputOption.activeBackground': a(P['cyan'], 0x30),
        'inputValidation.errorBackground': D['raised'],
        'inputValidation.errorBorder': P['red'],
        'inputValidation.warningBackground': D['raised'],
        'inputValidation.warningBorder': P['yellow'],
        'inputValidation.infoBackground': D['raised'],
        'inputValidation.infoBorder': P['blue'],
        'badge.background': P['brightGreen'],
        'badge.foreground': BG,
        'activityBarBadge.background': NEON['pink'],
        'activityBarBadge.foreground': '#FFFFFF',

        # ---- title / activity / side bar
        'titleBar.activeBackground': D['deep'],
        'titleBar.activeForeground': FG,
        'titleBar.inactiveBackground': D['deep'],
        'titleBar.inactiveForeground': D['lineNumber'],
        'titleBar.border': D['border'],
        'activityBar.background': D['deep'],
        'activityBar.foreground': P['cyan'],
        'activityBar.inactiveForeground': D['lineNumber'],
        'activityBar.activeBorder': NEON['pink'],
        'activityBar.border': D['border'],
        'sideBar.background': D['sunken'],
        'sideBar.foreground': FG,
        'sideBar.border': D['border'],
        'sideBarTitle.foreground': P['purple'],
        'sideBarSectionHeader.background': D['sunken'],
        'sideBarSectionHeader.foreground': P['cyan'],
        'sideBarSectionHeader.border': D['border'],

        # ---- lists / trees
        'list.activeSelectionBackground': a(P['purple'], 0x40),
        'list.activeSelectionForeground': '#FFFFFF',
        'list.inactiveSelectionBackground': a(P['purple'], 0x25),
        'list.hoverBackground': a(P['purple'], 0x18),
        'list.focusOutline': NEON['pink'],
        'list.highlightForeground': P['brightGreen'],
        'list.errorForeground': P['red'],
        'list.warningForeground': P['yellow'],
        'tree.indentGuidesStroke': D['inputBorder'],

        # ---- tabs / editor groups / breadcrumbs
        'editorGroupHeader.tabsBackground': D['sunken'],
        'editorGroupHeader.tabsBorder': D['border'],
        'editorGroup.border': D['border'],
        'editorGroup.dropBackground': a(P['purple'], 0x30),
        'tab.activeBackground': BG,
        'tab.activeForeground': '#FFFFFF',
        'tab.activeBorderTop': NEON['pink'],
        'tab.inactiveBackground': D['sunken'],
        'tab.inactiveForeground': D['muted'],
        'tab.border': D['border'],
        'tab.hoverBackground': D['line'],
        'tab.unfocusedActiveBorderTop': P['brightBlack'],
        'tab.activeModifiedBorder': P['yellow'],
        'tab.inactiveModifiedBorder': a(P['yellow'], 0x80),
        'breadcrumb.foreground': D['muted'],
        'breadcrumb.focusForeground': FG,
        'breadcrumb.activeSelectionForeground': P['brightGreen'],
        'breadcrumb.background': BG,

        # ---- editor
        'editor.background': BG,
        'editor.foreground': FG,
        'editorLineNumber.foreground': D['lineNumber'],
        'editorLineNumber.activeForeground': FG,
        'editorCursor.foreground': P['cursorColor'],
        'editorCursor.background': BG,
        'editor.lineHighlightBackground': a(D['line'], 0xB0),
        'editor.lineHighlightBorder': '#00000000',
        'editor.selectionBackground': a(P['selectionBackground'], 0x40),
        'editor.selectionHighlightBackground': a(P['selectionBackground'], 0x20),
        'editor.inactiveSelectionBackground': a(P['selectionBackground'], 0x25),
        'editor.wordHighlightBackground': a(P['cyan'], 0x28),
        'editor.wordHighlightStrongBackground': a(P['green'], 0x28),
        'editor.findMatchBackground': a(P['yellow'], 0x55),
        'editor.findMatchBorder': P['yellow'],
        'editor.findMatchHighlightBackground': a(P['yellow'], 0x25),
        'editor.findRangeHighlightBackground': a(P['purple'], 0x18),
        'editor.hoverHighlightBackground': a(P['cyan'], 0x20),
        'editor.rangeHighlightBackground': a(P['purple'], 0x18),
        'editorLink.activeForeground': P['blue'],
        'editorWhitespace.foreground': a(P['brightBlack'], 0x60),
        'editorIndentGuide.background1': D['border'],
        'editorIndentGuide.activeBackground1': P['brightBlack'],
        'editorRuler.foreground': D['border'],
        'editorCodeLens.foreground': D['muted'],
        'editorInlayHint.foreground': D['muted'],
        'editorInlayHint.background': a(D['raised'], 0xC0),
        'editorBracketMatch.background': a(P['cyan'], 0x30),
        'editorBracketMatch.border': P['cyan'],
        'editorBracketHighlight.foreground1': NEON['pink'],
        'editorBracketHighlight.foreground2': P['cyan'],
        'editorBracketHighlight.foreground3': P['yellow'],
        'editorBracketHighlight.foreground4': P['purple'],
        'editorBracketHighlight.foreground5': P['green'],
        'editorBracketHighlight.foreground6': P['blue'],
        'editorBracketHighlight.unexpectedBracket.foreground': P['red'],
        'editorError.foreground': P['red'],
        'editorWarning.foreground': P['yellow'],
        'editorInfo.foreground': P['blue'],
        'editorHint.foreground': P['brightGreen'],
        'editorGutter.background': BG,
        'editorGutter.addedBackground': P['green'],
        'editorGutter.modifiedBackground': P['yellow'],
        'editorGutter.deletedBackground': P['red'],
        'editorOverviewRuler.border': D['border'],
        'editorOverviewRuler.errorForeground': P['red'],
        'editorOverviewRuler.warningForeground': P['yellow'],
        'editorOverviewRuler.findMatchForeground': P['yellow'],
        'editorOverviewRuler.addedForeground': P['green'],
        'editorOverviewRuler.modifiedForeground': P['yellow'],
        'editorOverviewRuler.deletedForeground': P['red'],
        'editorWidget.background': D['raised'],
        'editorWidget.border': D['inputBorder'],
        'editorWidget.foreground': FG,
        'editorSuggestWidget.background': D['raised'],
        'editorSuggestWidget.border': D['inputBorder'],
        'editorSuggestWidget.foreground': FG,
        'editorSuggestWidget.highlightForeground': P['brightGreen'],
        'editorSuggestWidget.selectedBackground': a(P['purple'], 0x40),
        'editorHoverWidget.background': D['raised'],
        'editorHoverWidget.border': D['inputBorder'],
        'editorStickyScroll.background': BG,
        'editorStickyScrollHover.background': D['line'],
        'peekView.border': NEON['pink'],
        'peekViewEditor.background': D['sunken'],
        'peekViewResult.background': D['raised'],
        'peekViewTitle.background': D['raised'],
        'peekViewEditor.matchHighlightBackground': a(P['yellow'], 0x40),
        'peekViewResult.matchHighlightBackground': a(P['yellow'], 0x40),
        'minimap.background': BG,
        'minimap.selectionHighlight': a(P['selectionBackground'], 0x80),
        'minimap.findMatchHighlight': P['yellow'],
        'minimapGutter.addedBackground': P['green'],
        'minimapGutter.modifiedBackground': P['yellow'],
        'minimapGutter.deletedBackground': P['red'],

        # ---- diff
        'diffEditor.insertedTextBackground': a(P['green'], 0x20),
        'diffEditor.removedTextBackground': a(P['red'], 0x25),
        'diffEditor.insertedLineBackground': a(P['green'], 0x12),
        'diffEditor.removedLineBackground': a(P['red'], 0x15),

        # ---- git decorations (explorer / SCM)
        'gitDecoration.addedResourceForeground': P['green'],
        'gitDecoration.modifiedResourceForeground': P['yellow'],
        'gitDecoration.deletedResourceForeground': P['red'],
        'gitDecoration.renamedResourceForeground': P['cyan'],
        'gitDecoration.untrackedResourceForeground': P['brightGreen'],
        'gitDecoration.ignoredResourceForeground': D['lineNumber'],
        'gitDecoration.conflictingResourceForeground': P['selectionBackground'],
        'gitDecoration.stageModifiedResourceForeground': P['brightYellow'],
        'gitDecoration.stageDeletedResourceForeground': P['brightRed'],
        'gitDecoration.submoduleResourceForeground': P['purple'],

        # ---- panel / status bar (the purple path chip from the prompt)
        'panel.background': D['sunken'],
        'panel.border': D['border'],
        'panelTitle.activeForeground': FG,
        'panelTitle.activeBorder': NEON['pink'],
        'panelTitle.inactiveForeground': D['muted'],
        'statusBar.background': NEON['purple'],
        'statusBar.foreground': '#FFFFFF',
        'statusBar.border': NEON['purple'],
        'statusBar.debuggingBackground': P['selectionBackground'],
        'statusBar.debuggingForeground': BG,
        'statusBar.noFolderBackground': NEON['pink'],
        'statusBar.noFolderForeground': '#FFFFFF',
        'statusBarItem.hoverBackground': a('#FFFFFF', 0x25),
        'statusBarItem.remoteBackground': NEON['pink'],
        'statusBarItem.remoteForeground': '#FFFFFF',
        'statusBarItem.errorBackground': P['red'],
        'statusBarItem.errorForeground': BG,
        'statusBarItem.warningBackground': P['yellow'],
        'statusBarItem.warningForeground': BG,

        # ---- notifications / quick input / command center
        'notifications.background': D['raised'],
        'notifications.foreground': FG,
        'notifications.border': D['inputBorder'],
        'notificationCenterHeader.background': D['sunken'],
        'notificationsErrorIcon.foreground': P['red'],
        'notificationsWarningIcon.foreground': P['yellow'],
        'notificationsInfoIcon.foreground': P['blue'],
        'quickInput.background': D['raised'],
        'quickInput.foreground': FG,
        'quickInputList.focusBackground': a(P['purple'], 0x40),
        'pickerGroup.foreground': P['cyan'],
        'pickerGroup.border': D['inputBorder'],
        'commandCenter.background': D['sunken'],
        'commandCenter.border': D['inputBorder'],
        'commandCenter.foreground': FG,
        'keybindingLabel.background': D['sunken'],
        'keybindingLabel.foreground': FG,
        'keybindingLabel.border': D['inputBorder'],
        'keybindingLabel.bottomBorder': D['inputBorder'],
        'menu.background': D['raised'],
        'menu.foreground': FG,
        'menu.selectionBackground': a(P['purple'], 0x40),
        'menu.separatorBackground': D['inputBorder'],

        # ---- integrated terminal: exact Windows Terminal / iTerm2 values
        'terminal.background': BG,
        'terminal.foreground': FG,
        'terminalCursor.foreground': P['cursorColor'],
        'terminalCursor.background': BG,
        'terminal.selectionBackground': a(P['selectionBackground'], 0x80),
        'terminal.ansiBlack': P['black'],
        'terminal.ansiRed': P['red'],
        'terminal.ansiGreen': P['green'],
        'terminal.ansiYellow': P['yellow'],
        'terminal.ansiBlue': P['blue'],
        'terminal.ansiMagenta': P['purple'],
        'terminal.ansiCyan': P['cyan'],
        'terminal.ansiWhite': P['white'],
        'terminal.ansiBrightBlack': P['brightBlack'],
        'terminal.ansiBrightRed': P['brightRed'],
        'terminal.ansiBrightGreen': P['brightGreen'],
        'terminal.ansiBrightYellow': P['brightYellow'],
        'terminal.ansiBrightBlue': P['brightBlue'],
        'terminal.ansiBrightMagenta': P['brightPurple'],
        'terminal.ansiBrightCyan': P['brightCyan'],
        'terminal.ansiBrightWhite': P['brightWhite'],
        'terminal.border': D['border'],
        'terminalCommandDecoration.successBackground': P['green'],
        'terminalCommandDecoration.errorBackground': P['red'],
        'terminalCommandDecoration.defaultBackground': P['brightBlack'],
    }

    def rule(name, scope, color, style=None):
        r = {'name': name, 'scope': scope, 'settings': {'foreground': color}}
        if style:
            r['settings']['fontStyle'] = style
        return r

    token_colors = [
        rule('Comments', ['comment', 'punctuation.definition.comment', 'string.comment'], DERIVED['muted'], 'italic'),
        rule('Keywords and control flow', ['keyword', 'keyword.control', 'storage.type', 'storage.modifier'], P['purple']),
        rule('Operators', ['keyword.operator', 'punctuation.accessor', 'keyword.operator.comparison', 'keyword.operator.logical'], P['brightCyan']),
        rule('Strings', ['string', 'string.quoted', 'string.template', 'string.unquoted'], P['green']),
        rule('Escapes and regex', ['constant.character.escape', 'string.regexp', 'constant.other.placeholder'], P['brightGreen']),
        rule('Interpolation punctuation', ['punctuation.section.embedded', 'punctuation.definition.template-expression', 'punctuation.definition.variable'], NEON['pink']),
        rule('Numbers', ['constant.numeric'], P['yellow']),
        rule('Language constants', ['constant.language', 'support.constant', 'constant.other'], P['selectionBackground']),
        rule('Variables', ['variable', 'variable.other', 'variable.other.readwrite', 'meta.definition.variable'], P['cyan']),
        rule('Language variables (this, self, $_, $PSItem)', ['variable.language'], P['brightRed'], 'italic'),
        rule('Parameters', ['variable.parameter', 'meta.parameter'], P['brightPurple']),
        rule('Properties and members', ['variable.other.property', 'variable.other.object.property', 'support.variable.property', 'meta.object-literal.key'], P['brightCyan']),
        rule('Functions and cmdlets', ['entity.name.function', 'support.function', 'meta.function-call', 'variable.function'], P['blue']),
        rule('Types and classes', ['entity.name.type', 'entity.name.class', 'support.class', 'support.type', 'entity.other.inherited-class', 'storage.type.class'], P['brightYellow']),
        rule('Namespaces and modules', ['entity.name.namespace', 'entity.name.module', 'support.module'], P['brightYellow'], 'italic'),
        rule('Decorators and attributes', ['entity.name.function.decorator', 'meta.decorator', 'entity.other.attribute-name.class', 'support.function.attribute'], NEON['pink']),
        rule('Tags', ['entity.name.tag', 'meta.tag'], NEON['pink']),
        rule('Tag attributes', ['entity.other.attribute-name'], P['yellow'], 'italic'),
        rule('Punctuation', ['punctuation', 'meta.brace', 'punctuation.separator', 'punctuation.terminator'], DERIVED['muted']),
        rule('Invalid', ['invalid', 'invalid.illegal'], P['red'], 'underline'),
        rule('Deprecated', ['invalid.deprecated'], P['selectionBackground'], 'strikethrough'),
        rule('JSON keys', ['support.type.property-name.json'], P['cyan']),
        rule('Markdown headings', ['markup.heading', 'entity.name.section.markdown'], NEON['pink'], 'bold'),
        rule('Markdown bold', ['markup.bold'], P['yellow'], 'bold'),
        rule('Markdown italic', ['markup.italic'], P['purple'], 'italic'),
        rule('Markdown code', ['markup.inline.raw', 'markup.fenced_code', 'markup.raw'], P['green']),
        rule('Markdown links', ['markup.underline.link', 'string.other.link'], P['blue']),
        rule('Markdown quotes', ['markup.quote'], DERIVED['muted'], 'italic'),
        rule('Markdown lists', ['punctuation.definition.list.begin.markdown', 'beginning.punctuation.definition.list.markdown'], P['brightCyan']),
        rule('Diff inserted', ['markup.inserted'], P['green']),
        rule('Diff deleted', ['markup.deleted'], P['red']),
        rule('Diff changed', ['markup.changed'], P['yellow']),
    ]

    semantic = {
        'namespace': P['brightYellow'],
        'class': P['brightYellow'],
        'enum': P['brightYellow'],
        'interface': {'foreground': P['brightYellow'], 'italic': True},
        'struct': P['brightYellow'],
        'type': P['brightYellow'],
        'typeParameter': {'foreground': P['brightYellow'], 'italic': True},
        'function': P['blue'],
        'method': P['blue'],
        'macro': NEON['pink'],
        'decorator': NEON['pink'],
        'variable': P['cyan'],
        'variable.readonly': P['brightBlue'],
        'variable.defaultLibrary': {'foreground': P['brightRed'], 'italic': True},
        'parameter': P['brightPurple'],
        'property': P['brightCyan'],
        'enumMember': P['selectionBackground'],
        'event': P['brightGreen'],
        'keyword': P['purple'],
        'string': P['green'],
        'number': P['yellow'],
        'regexp': P['brightGreen'],
        'operator': P['brightCyan'],
        'comment': {'foreground': DERIVED['muted'], 'italic': True},
        '*.deprecated': {'strikethrough': True},
    }

    return {
        '$schema': 'vscode://schemas/color-theme',
        'name': 'CyberPunk++',
        'type': 'dark',
        'semanticHighlighting': True,
        'colors': colors,
        'tokenColors': token_colors,
        'semanticTokenColors': semantic,
    }


# ------------------------------------------------------------------ icon theme
# Catppuccin palette variable -> CyberPunk++ color
ICON_MAP = {
    'text':      P['foreground'],
    'blue':      P['blue'],
    'yellow':    P['yellow'],
    'green':     P['green'],
    'overlay1':  DERIVED['muted'],
    'peach':     P['selectionBackground'],
    'red':       P['red'],
    'mauve':     P['purple'],
    'sky':       P['cyan'],
    'sapphire':  P['brightBlue'],
    'pink':      P['brightRed'],
    'teal':      P['brightGreen'],
    'maroon':    NEON['pink'],
    'lavender':  P['brightPurple'],
    'rosewater': P['brightYellow'],
    'flamingo':  P['brightRed'],
}

# Extra associations for this repo's own file types
EXTRA_EXTENSIONS = {
    'zsh-theme': 'bash',
    'itermcolors': 'apple',
    'omp.json': 'json',
    'omp.yaml': 'yaml',
    'omp.toml': 'toml',
}


def icon_theme(src_dir: Path, manifest_path: Path):
    out_dir = VSCODE / 'icons'
    svg_out = out_dir / 'icons'
    if svg_out.exists():
        shutil.rmtree(svg_out)
    svg_out.mkdir(parents=True)

    var_re = re.compile(r'var\(--vscode-ctp-([a-z0-9]+)\)')
    unknown = set()

    def sub(m):
        name = m.group(1)
        if name not in ICON_MAP:
            unknown.add(name)
            return m.group(0)
        return ICON_MAP[name]

    count = 0
    for svg in sorted(src_dir.glob('*.svg')):
        text = var_re.sub(sub, svg.read_text(encoding='utf-8'))
        (svg_out / svg.name).write_text(text, encoding='utf-8', newline='\n')
        count += 1
    if unknown:
        sys.exit(f'Unmapped Catppuccin colors: {sorted(unknown)}. Add them to ICON_MAP.')

    manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
    for ext, icon in EXTRA_EXTENSIONS.items():
        if icon in manifest['iconDefinitions']:
            manifest['fileExtensions'].setdefault(ext, icon)

    # Every referenced icon must exist
    refs = set()
    for key in ('languageIds', 'fileExtensions', 'fileNames', 'folderNames', 'folderNamesExpanded'):
        refs.update(manifest.get(key, {}).values())
    refs.update(manifest[k] for k in ('file', 'folder', 'folderExpanded', 'rootFolder', 'rootFolderExpanded'))
    missing = refs - set(manifest['iconDefinitions'])
    if missing:
        sys.exit(f'Icon manifest references missing icons: {sorted(missing)[:20]}')
    for d in manifest['iconDefinitions'].values():
        if not (out_dir / d['iconPath']).exists():
            sys.exit(f'Icon file missing: {d["iconPath"]}')

    (out_dir / 'cyberpunkplusplus-icon-theme.json').write_text(
        json.dumps(manifest, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(f'icon theme : {count} recolored SVGs, {len(manifest["fileExtensions"])} extensions, '
          f'{len(manifest["fileNames"])} file names, {len(manifest["folderNames"])} folder names')


def settings_snippet(theme):
    """No-extension variant for managed devices: the same theme as user settings,
    scoped to the built-in Default Dark Modern theme."""
    base = '[Default Dark Modern]'
    snippet = {
        'workbench.colorTheme': 'Default Dark Modern',
        'workbench.colorCustomizations': {base: theme['colors']},
        'editor.tokenColorCustomizations': {base: {'textMateRules': theme['tokenColors']}},
        'editor.semanticTokenColorCustomizations': {base: {'enabled': True, 'rules': theme['semanticTokenColors']}},
    }
    header = ('// CyberPunk++ for VS Code without installing an extension.\n'
              '// Generated from themes/cyberpunkplusplus-color-theme.json by tools/build.py logic.\n'
              '// Paste the four keys below into your user settings.json (merge if a key already exists).\n'
              '// The colors are scoped to Default Dark Modern, so switching to another theme turns them off cleanly.\n')
    target = VSCODE / 'settings-snippet' / 'cyberpunkplusplus.settings.jsonc'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(header + json.dumps(snippet, indent=4) + '\n', encoding='utf-8', newline='\n')
    print('settings   : managed-device snippet written')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--catppuccin-icons', type=Path, help='Path to catppuccin/vscode-icons icons/css-variables')
    ap.add_argument('--catppuccin-manifest', type=Path, help='Compiled Catppuccin icon theme JSON')
    args = ap.parse_args()

    theme = color_theme()
    target = VSCODE / 'themes' / 'cyberpunkplusplus-color-theme.json'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(theme, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(f'color theme: {len(theme["colors"])} UI colors, {len(theme["tokenColors"])} token rules, '
          f'{len(theme["semanticTokenColors"])} semantic rules')
    settings_snippet(theme)

    if args.catppuccin_icons and args.catppuccin_manifest:
        icon_theme(args.catppuccin_icons, args.catppuccin_manifest)
    elif args.catppuccin_icons or args.catppuccin_manifest:
        sys.exit('Pass both --catppuccin-icons and --catppuccin-manifest to rebuild icons.')


if __name__ == '__main__':
    main()
