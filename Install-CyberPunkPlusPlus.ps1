<#
.SYNOPSIS
    Installs the CyberPunk++ Oh My Posh theme and Windows Terminal color scheme.

.DESCRIPTION
    1. Verifies prerequisites (Windows, Oh My Posh, Nerd Font) and offers to fix what is missing.
    2. Copies the theme to an upgrade-proof location: $HOME\.config\ohmyposh\
    3. Optionally wires the theme into your PowerShell profile(s) with a managed,
       idempotent block (re-running the installer updates the block instead of duplicating it).
    4. Optionally adds the CyberPunk++ color scheme to Windows Terminal's settings.json
       and applies it as the default for all profiles.

    Every file it changes is backed up first (<file>.cyberpunk-<timestamp>.bak), and
    settings.json is validated after writing; if validation fails, the backup is restored.

    Compatible with Windows PowerShell 5.1 and PowerShell 7+.

.PARAMETER Yes
    Answer "Yes" to every prompt (unattended install).

.PARAMETER SkipTheme
    Do not modify any PowerShell profile.

.PARAMETER SkipColorScheme
    Do not modify Windows Terminal settings.

.PARAMETER ProfilePath
    Explicit profile file(s) to update instead of auto-detection.

.PARAMETER TerminalSettingsPath
    Explicit Windows Terminal settings.json path instead of auto-detection.

.EXAMPLE
    .\Install-CyberPunkPlusPlus.ps1
    Interactive install with prompts for each step.

.EXAMPLE
    .\Install-CyberPunkPlusPlus.ps1 -Yes
    Unattended install: theme, profile, color scheme.

.EXAMPLE
    .\Install-CyberPunkPlusPlus.ps1 -WhatIf
    Shows every change the installer would make without writing anything.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Yes,
    [switch]$SkipTheme,
    [switch]$SkipColorScheme,
    [string[]]$ProfilePath,
    [string]$TerminalSettingsPath
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# ==============================================================================
#  Constants
# ==============================================================================
$Script:ThemeName       = 'CyberPunk++'
$Script:ThemeFileName   = 'cyberpunkplusplus.omp.json'
$Script:SchemeFileName  = 'cyberpunkplusplus.scheme.json'
$Script:BlockStart      = '# >>> CyberPunk++ (managed by Install-CyberPunkPlusPlus.ps1) >>>'
$Script:BlockEnd        = '# <<< CyberPunk++ <<<'
$Script:Timestamp       = Get-Date -Format 'yyyyMMdd-HHmmss'
$Script:RepoRoot        = $PSScriptRoot
$Script:ThemeSource     = Join-Path (Join-Path $Script:RepoRoot 'theme') $Script:ThemeFileName
$Script:SchemeSource    = Join-Path (Join-Path $Script:RepoRoot 'terminal') $Script:SchemeFileName
$Script:ThemeTargetDir  = Join-Path (Join-Path $HOME '.config') 'ohmyposh'
$Script:ThemeTarget     = Join-Path $Script:ThemeTargetDir $Script:ThemeFileName
$Script:Utf8NoBom       = New-Object System.Text.UTF8Encoding $false
$Script:Utf8Bom         = New-Object System.Text.UTF8Encoding $true
$Script:Results         = New-Object System.Collections.Generic.List[object]
$script:NerdFontFound   = $false
$script:InstalledMeslo  = $false
$Script:IsWin           = ($PSVersionTable.PSEdition -eq 'Desktop') -or ((Get-Variable IsWindows -ErrorAction SilentlyContinue) -and $IsWindows)

# ==============================================================================
#  Console helpers
# ==============================================================================
function Write-Step    ([string]$Text) { Write-Host ''; Write-Host "==> $Text" -ForegroundColor Magenta }
function Write-Ok      ([string]$Text) { Write-Host "  [ OK ] $Text" -ForegroundColor Green }
function Write-Info    ([string]$Text) { Write-Host "  [INFO] $Text" -ForegroundColor Cyan }
function Write-Warn    ([string]$Text) { Write-Host "  [WARN] $Text" -ForegroundColor Yellow }
function Write-Fail    ([string]$Text) { Write-Host "  [FAIL] $Text" -ForegroundColor Red }

function Add-Result([string]$Step, [string]$Status, [string]$Detail) {
    $Script:Results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Detail = $Detail })
}

function Confirm-Choice {
    param(
        [Parameter(Mandatory)][string]$Question,
        [bool]$DefaultYes = $true
    )
    if ($Yes) { Write-Info "$Question -> Yes (-Yes)"; return $true }
    $choices = [System.Management.Automation.Host.ChoiceDescription[]]@(
        (New-Object System.Management.Automation.Host.ChoiceDescription '&Yes', 'Proceed'),
        (New-Object System.Management.Automation.Host.ChoiceDescription '&No', 'Skip')
    )
    $default = 1
    if ($DefaultYes) { $default = 0 }
    try {
        return ($Host.UI.PromptForChoice('', "  $Question", $choices, $default) -eq 0)
    }
    catch {
        # Non-interactive host (e.g. redirected input): fall back to the default
        Write-Warn "No interactive console available; using default answer for: $Question"
        return $DefaultYes
    }
}

# ==============================================================================
#  File helpers
# ==============================================================================
function Backup-File([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $backup = "$Path.cyberpunk-$($Script:Timestamp).bak"
    Copy-Item -LiteralPath $Path -Destination $backup -Force
    return $backup
}

function Read-TextFile([string]$Path) {
    # ReadAllText honors any BOM and defaults to UTF-8, unlike Get-Content in Windows PowerShell 5.1
    return [System.IO.File]::ReadAllText($Path)
}

# Converts JSONC (comments + trailing commas, as used by Windows Terminal) into strict JSON.
# A character scanner is used instead of regex so that // or /* inside strings
# (URLs, font names, command lines) are never mistaken for comments.
function ConvertFrom-Jsonc([string]$Text) {
    $sb = New-Object System.Text.StringBuilder $Text.Length
    $i = 0; $n = $Text.Length; $inString = $false
    while ($i -lt $n) {
        $c = $Text[$i]
        if ($inString) {
            [void]$sb.Append($c)
            if ($c -eq '\' -and ($i + 1) -lt $n) { [void]$sb.Append($Text[$i + 1]); $i += 2; continue }
            if ($c -eq '"') { $inString = $false }
            $i++; continue
        }
        if ($c -eq '"') { $inString = $true; [void]$sb.Append($c); $i++; continue }
        if ($c -eq '/' -and ($i + 1) -lt $n -and $Text[$i + 1] -eq '/') {
            while ($i -lt $n -and $Text[$i] -ne "`n") { $i++ }
            continue
        }
        if ($c -eq '/' -and ($i + 1) -lt $n -and $Text[$i + 1] -eq '*') {
            $i += 2
            while (($i + 1) -lt $n -and -not ($Text[$i] -eq '*' -and $Text[$i + 1] -eq '/')) { $i++ }
            $i += 2; continue
        }
        if ($c -eq ',') {
            # Drop trailing commas: look ahead past whitespace (comments already handled as we go)
            $j = $i + 1
            while ($j -lt $n -and [char]::IsWhiteSpace($Text[$j])) { $j++ }
            if ($j -lt $n -and ($Text[$j] -eq '}' -or $Text[$j] -eq ']')) { $i++; continue }
        }
        [void]$sb.Append($c); $i++
    }
    return $sb.ToString()
}

# Adds or replaces a property on a PSCustomObject (works in 5.1 and 7)
function Set-JsonProperty($Object, [string]$Name, $Value) {
    if ($Object.PSObject.Properties[$Name]) { $Object.$Name = $Value }
    else { $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}

# ==============================================================================
#  Step 1: prerequisites
# ==============================================================================
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

function Test-Prerequisites {
    Write-Step 'Checking prerequisites'

    if (-not $Script:IsWin) {
        Write-Warn 'This installer targets Windows (PowerShell profile + Windows Terminal). Use zsh\cyberpunkplusplus.zsh-theme on macOS/Linux.'
    }
    Write-Ok "PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"

    foreach ($f in @($Script:ThemeSource, $Script:SchemeSource)) {
        if (-not (Test-Path -LiteralPath $f)) {
            throw "Required repo file not found: $f. Run the installer from the root of the CyberPunk++ repo."
        }
    }
    try { $null = (Read-TextFile $Script:ThemeSource) | ConvertFrom-Json }
    catch { throw "Theme file is not valid JSON: $($Script:ThemeSource). $($_.Exception.Message)" }
    try { $null = (Read-TextFile $Script:SchemeSource) | ConvertFrom-Json }
    catch { throw "Scheme file is not valid JSON: $($Script:SchemeSource). $($_.Exception.Message)" }
    Write-Ok 'Repo files present and valid JSON'

    # ---- Oh My Posh
    $omp = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if (-not $omp) {
        Write-Warn 'Oh My Posh is not installed (oh-my-posh not found on PATH).'
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget -and (Confirm-Choice 'Install Oh My Posh now with winget?')) {
            if ($PSCmdlet.ShouldProcess('JanDeDobbeleer.OhMyPosh', 'winget install')) {
                & winget install JanDeDobbeleer.OhMyPosh --source winget --accept-package-agreements --accept-source-agreements
                if ($LASTEXITCODE -ne 0) { throw "winget install failed with exit code $LASTEXITCODE." }
                Update-SessionPath
                $omp = Get-Command oh-my-posh -ErrorAction SilentlyContinue
            }
        }
        elseif (-not $winget) {
            Write-Warn 'winget is not available. Install Oh My Posh manually: https://ohmyposh.dev/docs/installation/windows'
        }
    }
    if ($omp) {
        $ver = (& oh-my-posh version 2>$null)
        Write-Ok "Oh My Posh $ver"
        Add-Result 'Oh My Posh' 'OK' "$ver"
    }
    else {
        Write-Warn 'Continuing without Oh My Posh; the profile block stays inactive until it is installed.'
        Add-Result 'Oh My Posh' 'WARN' 'Not installed'
    }

    # ---- Nerd Font (registry check, per-user and machine-wide)
    $script:NerdFontFound = $false
    if ($Script:IsWin) {
        $fontKeys = @(
            'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts',
            'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
        )
        foreach ($k in $fontKeys) {
            if (Test-Path $k) {
                $names = (Get-Item $k).GetValueNames()
                if ($names | Where-Object { $_ -match 'Nerd Font|\bNF\b|NFM\b' }) { $script:NerdFontFound = $true }
            }
        }
        if ($script:NerdFontFound) {
            Write-Ok 'Nerd Font detected'
            Add-Result 'Nerd Font' 'OK' 'Detected'
        }
        else {
            Write-Warn 'No Nerd Font detected; theme icons will render as boxes without one.'
            if ($omp -and (Confirm-Choice 'Install MesloLGM Nerd Font with Oh My Posh (per-user)?')) {
                if ($PSCmdlet.ShouldProcess('Meslo Nerd Font', 'oh-my-posh font install')) {
                    & oh-my-posh font install meslo --user
                    if ($LASTEXITCODE -eq 0) {
                        $script:NerdFontFound = $true
                        $script:InstalledMeslo = $true
                        Write-Ok 'MesloLGM Nerd Font installed'
                        Add-Result 'Nerd Font' 'OK' 'Installed MesloLGM Nerd Font'
                    }
                    else {
                        Write-Warn "Font install failed (exit $LASTEXITCODE). Install one manually from https://www.nerdfonts.com"
                        Add-Result 'Nerd Font' 'WARN' 'Install failed'
                    }
                }
            }
            else {
                Add-Result 'Nerd Font' 'WARN' 'Not installed'
            }
        }
    }
}

# ==============================================================================
#  Step 2: theme file
# ==============================================================================
function Install-ThemeFile {
    Write-Step "Installing theme file to $($Script:ThemeTargetDir)"
    if (-not (Test-Path -LiteralPath $Script:ThemeTargetDir)) {
        if ($PSCmdlet.ShouldProcess($Script:ThemeTargetDir, 'Create directory')) {
            $null = New-Item -ItemType Directory -Path $Script:ThemeTargetDir -Force
        }
    }
    if (Test-Path -LiteralPath $Script:ThemeTarget) {
        $same = (Get-FileHash -LiteralPath $Script:ThemeTarget).Hash -eq (Get-FileHash -LiteralPath $Script:ThemeSource).Hash
        if ($same) {
            Write-Ok 'Theme already installed and up to date'
            Add-Result 'Theme file' 'OK' 'Already up to date'
            return
        }
        if ($PSCmdlet.ShouldProcess($Script:ThemeTarget, 'Back up existing theme')) {
            $bak = Backup-File $Script:ThemeTarget
            Write-Info "Existing theme backed up: $bak"
        }
    }
    if ($PSCmdlet.ShouldProcess($Script:ThemeTarget, 'Copy theme')) {
        Copy-Item -LiteralPath $Script:ThemeSource -Destination $Script:ThemeTarget -Force
        Write-Ok "Theme installed: $($Script:ThemeTarget)"
        Add-Result 'Theme file' 'OK' $Script:ThemeTarget
    }
}

# ==============================================================================
#  Step 3: PowerShell profile(s)
# ==============================================================================
function Get-ProfileBlock {
    # ASCII-only on purpose: Windows PowerShell 5.1 can misread non-ASCII in profiles
    return @'
# >>> CyberPunk++ (managed by Install-CyberPunkPlusPlus.ps1) >>>
# Changes inside this block are replaced when the installer runs again.
$CyberPunkTheme = Join-Path (Join-Path (Join-Path $HOME '.config') 'ohmyposh') 'cyberpunkplusplus.omp.json'
if ((Get-Command oh-my-posh -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $CyberPunkTheme)) {
    oh-my-posh init pwsh --config $CyberPunkTheme | Invoke-Expression

    # Live CPU % for the sysinfo chip: one PerformanceCounter, read once per prompt
    $global:CyberPunkCpuCounter = $null
    foreach ($spec in @(@('Processor Information', '% Processor Utility'), @('Processor', '% Processor Time'))) {
        try {
            $global:CyberPunkCpuCounter = New-Object System.Diagnostics.PerformanceCounter($spec[0], $spec[1], '_Total')
            [void]$global:CyberPunkCpuCounter.NextValue()
            break
        }
        catch { $global:CyberPunkCpuCounter = $null }
    }

    function global:Set-CyberPunkContext {
        if ($global:CyberPunkCpuCounter) {
            try { $env:POSH_CPU = [int][math]::Min([math]::Round($global:CyberPunkCpuCounter.NextValue()), 100) }
            catch { Remove-Item Env:\POSH_CPU -ErrorAction SilentlyContinue }
        }
    }
    New-Alias -Name 'Set-PoshContext' -Value 'Set-CyberPunkContext' -Scope Global -Force
}
# <<< CyberPunk++ <<<
'@
}

function Get-ProfileTargets {
    if ($ProfilePath) { return $ProfilePath }
    $docs = [Environment]::GetFolderPath('MyDocuments')   # follows OneDrive folder redirection
    $targets = @()
    $pwsh7 = Join-Path (Join-Path $docs 'PowerShell') 'Microsoft.PowerShell_profile.ps1'
    $ps51  = Join-Path (Join-Path $docs 'WindowsPowerShell') 'Microsoft.PowerShell_profile.ps1'

    $targets += $PROFILE.CurrentUserCurrentHost
    $other = if ($PSVersionTable.PSEdition -eq 'Core') { $ps51 } else { $pwsh7 }
    $otherName = if ($PSVersionTable.PSEdition -eq 'Core') { 'Windows PowerShell 5.1' } else { 'PowerShell 7' }
    $otherInstalled = if ($PSVersionTable.PSEdition -eq 'Core') { $Script:IsWin } else { [bool](Get-Command pwsh -ErrorAction SilentlyContinue) }
    if ($Script:IsWin -and $otherInstalled -and ($other -ne $targets[0])) {
        if (Confirm-Choice "Also configure the $otherName profile ($other)?" $true) { $targets += $other }
    }
    return $targets
}

function Update-ProfileFile([string]$Path) {
    $content = ''
    if (Test-Path -LiteralPath $Path) { $content = Read-TextFile $Path }
    $original = $content
    $nl = if ($content -match "`r`n") { "`r`n" } else { [Environment]::NewLine }

    # 1) Remove the legacy manual NEON GRID block from earlier setups, if present
    $legacy = [regex]'(?ms)^# =+ NEON GRID :: Oh My Posh =+\r?\n.*?^# =+\s*$\r?\n?'
    if ($legacy.IsMatch($content)) {
        $content = $legacy.Replace($content, '')
        Write-Info "Removed legacy NEON GRID block from $Path"
    }

    # 2) Comment out other oh-my-posh init lines so only one prompt engine initializes
    $lines = $content -split '\r?\n'
    $inBlock = $false
    $disabled = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -eq $Script:BlockStart) { $inBlock = $true; continue }
        if ($lines[$i] -eq $Script:BlockEnd)   { $inBlock = $false; continue }
        if (-not $inBlock -and $lines[$i] -match '^(?!\s*#).*\boh-my-posh(\.exe)?[''"]?\s+init\b') {
            $lines[$i] = "# [disabled by CyberPunk++ installer] $($lines[$i])"
            $disabled++
        }
    }
    $content = $lines -join $nl
    if ($disabled) { Write-Info "Commented out $disabled existing oh-my-posh init line(s)" }

    # 3) Insert or replace the managed block
    $block = (Get-ProfileBlock) -replace '\r?\n', $nl
    $managed = [regex]('(?ms)^' + [regex]::Escape($Script:BlockStart) + '.*?^' + [regex]::Escape($Script:BlockEnd) + '[^\r\n]*')
    if ($managed.IsMatch($content)) {
        $content = $managed.Replace($content, { param($m) $block }, 1)
        $action = 'updated'
    }
    else {
        $content = $content.TrimEnd()
        if ($content.Length -gt 0) { $content += $nl + $nl }
        $content += $block
        $action = 'added'
    }
    $content = $content.TrimEnd() + $nl

    if ($content -eq $original) {
        Write-Ok "Profile already up to date: $Path"
        Add-Result 'Profile' 'OK' "Up to date: $Path"
        return
    }

    if ($PSCmdlet.ShouldProcess($Path, "Write CyberPunk++ profile block ($action)")) {
        $dir = Split-Path -Parent $Path
        if (-not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
        $bak = Backup-File $Path
        if ($bak) { Write-Info "Backup: $bak" }
        # UTF-8 with BOM: read correctly by both Windows PowerShell 5.1 and PowerShell 7
        [System.IO.File]::WriteAllText($Path, $content, $Script:Utf8Bom)
        Write-Ok "Profile block $action`: $Path"
        Add-Result 'Profile' 'OK' "Block $action`: $Path"
    }
}

function Set-ThemeInProfile {
    Write-Step 'PowerShell profile'
    if ($SkipTheme) { Write-Info 'Skipped (-SkipTheme)'; Add-Result 'Profile' 'SKIP' '-SkipTheme'; return }
    if (-not (Confirm-Choice "Set $($Script:ThemeName) as your Oh My Posh theme (updates `$PROFILE)?")) {
        Write-Info 'Skipped by user'
        Add-Result 'Profile' 'SKIP' 'Declined'
        return
    }

    foreach ($p in (Get-ProfileTargets)) {
        try { Update-ProfileFile $p }
        catch {
            Write-Fail "Could not update $p`: $($_.Exception.Message)"
            Add-Result 'Profile' 'FAIL' "$p`: $($_.Exception.Message)"
        }
    }

    # Profiles do not load at all under a Restricted policy
    if ($Script:IsWin) {
        $policy = Get-ExecutionPolicy
        if ($policy -in @('Restricted', 'AllSigned')) {
            Write-Warn "Execution policy is '$policy'; your profile will not load (or needs signing)."
            if (Confirm-Choice "Set CurrentUser execution policy to RemoteSigned?") {
                if ($PSCmdlet.ShouldProcess('CurrentUser', 'Set-ExecutionPolicy RemoteSigned')) {
                    try {
                        Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force
                        Write-Ok 'Execution policy set to RemoteSigned (CurrentUser)'
                    }
                    catch {
                        Write-Warn "Could not change execution policy (likely enforced by Group Policy): $($_.Exception.Message)"
                    }
                }
            }
        }
    }
}

# ==============================================================================
#  Step 4: Windows Terminal color scheme
# ==============================================================================
function Get-TerminalSettingsPath {
    if ($TerminalSettingsPath) {
        if (-not (Test-Path -LiteralPath $TerminalSettingsPath)) { throw "settings.json not found: $TerminalSettingsPath" }
        return $TerminalSettingsPath
    }
    $local = $env:LOCALAPPDATA
    if (-not $local) { return $null }
    $candidates = [ordered]@{
        'Windows Terminal'             = Join-Path $local 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
        'Windows Terminal Preview'     = Join-Path $local 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'
        'Windows Terminal Canary'      = Join-Path $local 'Packages\Microsoft.WindowsTerminalCanary_8wekyb3d8bbwe\LocalState\settings.json'
        'Windows Terminal (unpackaged)' = Join-Path $local 'Microsoft\Windows Terminal\settings.json'
    }
    $found = @($candidates.GetEnumerator() | Where-Object { Test-Path -LiteralPath $_.Value })
    if ($found.Count -eq 0) { return $null }
    if ($found.Count -eq 1) { return $found[0].Value }

    if ($Yes) { Write-Info "Multiple installs found; using $($found[0].Key) (-Yes)"; return $found[0].Value }
    $choices = @()
    for ($i = 0; $i -lt $found.Count; $i++) {
        $choices += New-Object System.Management.Automation.Host.ChoiceDescription "&$($i + 1) $($found[$i].Key)", $found[$i].Value
    }
    $pick = $Host.UI.PromptForChoice('', '  Multiple Windows Terminal installs found. Which one?', [System.Management.Automation.Host.ChoiceDescription[]]$choices, 0)
    return $found[$pick].Value
}

function Set-TerminalColorScheme {
    Write-Step 'Windows Terminal color scheme'
    if ($SkipColorScheme) { Write-Info 'Skipped (-SkipColorScheme)'; Add-Result 'Color scheme' 'SKIP' '-SkipColorScheme'; return }
    if (-not (Confirm-Choice "Add and apply the $($Script:ThemeName) color scheme in Windows Terminal (modifies settings.json)?")) {
        Write-Info 'Skipped by user'
        Add-Result 'Color scheme' 'SKIP' 'Declined'
        return
    }

    $settingsPath = Get-TerminalSettingsPath
    if (-not $settingsPath) {
        Write-Warn 'Windows Terminal settings.json not found. Launch Windows Terminal once (it creates the file), then re-run.'
        Add-Result 'Color scheme' 'WARN' 'settings.json not found'
        return
    }
    Write-Info "Using $settingsPath"

    # ---- Parse (JSONC tolerant)
    $raw = Read-TextFile $settingsPath
    try {
        $settings = (ConvertFrom-Jsonc $raw) | ConvertFrom-Json
    }
    catch {
        Write-Fail "settings.json could not be parsed; it was NOT modified. $($_.Exception.Message)"
        Add-Result 'Color scheme' 'FAIL' 'settings.json parse error'
        return
    }
    $before = $settings | ConvertTo-Json -Depth 100
    $scheme = (Read-TextFile $Script:SchemeSource) | ConvertFrom-Json

    # ---- Upsert the scheme by name
    $schemes = @()
    if ($settings.PSObject.Properties['schemes'] -and $settings.schemes) { $schemes = @($settings.schemes) }
    $existing = @($schemes | Where-Object { $_.name -eq $Script:ThemeName })
    $schemes = @($schemes | Where-Object { $_.name -ne $Script:ThemeName }) + @($scheme)
    Set-JsonProperty $settings 'schemes' $schemes
    if ($existing.Count) { Write-Info "Replacing existing '$($Script:ThemeName)' scheme definition" }

    # ---- Apply as default for all profiles
    if (-not $settings.PSObject.Properties['profiles']) {
        Set-JsonProperty $settings 'profiles' ([pscustomobject]@{ defaults = [pscustomobject]@{}; list = @() })
    }
    $profilesNode = $settings.profiles
    $overrides = @()
    if ($profilesNode -is [System.Array]) {
        # Legacy format: profiles is a plain array, so set the scheme on each profile
        foreach ($p in $profilesNode) { Set-JsonProperty $p 'colorScheme' $Script:ThemeName }
        Write-Info 'Legacy profiles array detected; scheme set on every profile'
    }
    else {
        if (-not $profilesNode.PSObject.Properties['defaults'] -or $null -eq $profilesNode.defaults) {
            Set-JsonProperty $profilesNode 'defaults' ([pscustomobject]@{})
        }
        Set-JsonProperty $profilesNode.defaults 'colorScheme' $Script:ThemeName

        if ($script:InstalledMeslo) {
            $font = [pscustomobject]@{ face = 'MesloLGM Nerd Font' }
            if ($profilesNode.defaults.PSObject.Properties['font'] -and $profilesNode.defaults.font) {
                Set-JsonProperty $profilesNode.defaults.font 'face' 'MesloLGM Nerd Font'
            }
            else { Set-JsonProperty $profilesNode.defaults 'font' $font }
            Write-Info 'Default font set to MesloLGM Nerd Font'
        }

        # Profiles with their own colorScheme override the defaults
        if ($profilesNode.PSObject.Properties['list'] -and $profilesNode.list) {
            $overrides = @($profilesNode.list | Where-Object {
                $_.PSObject.Properties['colorScheme'] -and $_.colorScheme -and $_.colorScheme -ne $Script:ThemeName
            })
        }
        if ($overrides.Count) {
            $names = ($overrides | ForEach-Object { "'$($_.name)' ($($_.colorScheme))" }) -join ', '
            Write-Warn "These profiles set their own color scheme and will ignore the default: $names"
            if (Confirm-Choice 'Switch those profiles to CyberPunk++ as well?') {
                foreach ($o in $overrides) { $o.colorScheme = $Script:ThemeName }
                Write-Info "Updated $($overrides.Count) profile override(s)"
            }
        }
    }

    # ---- Serialize, write, validate, roll back on failure
    $json = $settings | ConvertTo-Json -Depth 100
    $hasComments = $raw -ne (ConvertFrom-Jsonc $raw)
    if ($json -eq $before -and -not $hasComments) {
        Write-Ok "Color scheme '$($Script:ThemeName)' already installed and applied"
        Add-Result 'Color scheme' 'OK' 'Already up to date'
        return
    }
    if ($PSCmdlet.ShouldProcess($settingsPath, 'Write color scheme and defaults')) {
        $bak = Backup-File $settingsPath
        Write-Info "Backup: $bak"
        try {
            [System.IO.File]::WriteAllText($settingsPath, $json, $Script:Utf8NoBom)
            $verify = (Read-TextFile $settingsPath) | ConvertFrom-Json
            $ok = @($verify.schemes | Where-Object { $_.name -eq $Script:ThemeName }).Count -eq 1
            if (-not $ok) { throw 'Verification failed: scheme not found after write.' }
            Write-Ok "Color scheme '$($Script:ThemeName)' added and set as default"
            Write-Info 'Note: comments in settings.json are not preserved; the original is in the backup.'
            Add-Result 'Color scheme' 'OK' $settingsPath
        }
        catch {
            Copy-Item -LiteralPath $bak -Destination $settingsPath -Force
            Write-Fail "Write failed, original settings.json restored from backup. $($_.Exception.Message)"
            Add-Result 'Color scheme' 'FAIL' 'Restored from backup'
        }
    }
}

# ==============================================================================
#  Main
# ==============================================================================
Write-Host ''
Write-Host '  //  CyberPunk++ installer  //' -ForegroundColor Magenta
Write-Host '  Oh My Posh theme + Windows Terminal color scheme' -ForegroundColor DarkGray

try {
    Test-Prerequisites
    Install-ThemeFile
    Set-ThemeInProfile
    Set-TerminalColorScheme
}
catch {
    Write-Fail $_.Exception.Message
    Add-Result 'Installer' 'FAIL' $_.Exception.Message
}

Write-Step 'Summary'
$Script:Results | Format-Table -AutoSize | Out-Host

if (@($Script:Results | Where-Object Status -eq 'FAIL').Count) {
    Write-Host '  Finished with errors. Review the [FAIL] lines above; backups were kept next to each changed file.' -ForegroundColor Red
    exit 1
}
elseif ($WhatIfPreference) {
    Write-Host '  WhatIf run complete: nothing was changed.' -ForegroundColor Cyan
}
else {
    Write-Host ''
    Write-Host '  All set. Open a NEW Windows Terminal window, tab, or session to see CyberPunk++ in action.' -ForegroundColor Green
    Write-Host '  (The current session keeps its old prompt until it is restarted.)' -ForegroundColor DarkGray
    Write-Host ''
}

# Explicit success code: native tools called above (winget, oh-my-posh) can leave a
# non-zero $LASTEXITCODE behind even when every step succeeded.
exit 0
