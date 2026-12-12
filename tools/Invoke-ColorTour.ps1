#requires -Version 7.2
<#
.SYNOPSIS
    Real commands, real output: a tour that makes PowerShell 7 and git light up
    every slot of your Windows Terminal color scheme.
.DESCRIPTION
    Builds a throwaway sandbox in %TEMP% (files, a git repo with a fake remote,
    branches, a tag, staged/unstaged/untracked changes), runs genuine commands
    against it, then deletes the sandbox. Nothing outside %TEMP% is touched.
.EXAMPLE
    . .\Invoke-ColorTour.ps1
    Invoke-ColorTour
.EXAMPLE
    Invoke-ColorTour -KeepSandbox    # leave the sandbox behind to poke at it yourself
#>
function Invoke-ColorTour {
    [CmdletBinding()]
    param(
        [switch]$KeepSandbox
    )

    $root  = Join-Path ([IO.Path]::GetTempPath()) ("ColorTour_" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $files = Join-Path $root 'files'
    $null  = New-Item -ItemType Directory -Path $files -Force

    function Show-Stage([string]$Title, [string]$Command) {
        Write-Host ''
        Write-Host ('=' * 78)
        Write-Host "  $Title"
        Write-Host "  PS> $Command"
        Write-Host ('=' * 78)
    }

    try {
        # ------------------------------------------------------------------ sandbox files
        $null = New-Item -ItemType Directory -Path (Join-Path $files 'Modules'), (Join-Path $files 'Scripts')
        Set-Content -Path (Join-Path $files 'Deploy.ps1')  -Value 'Write-Output "deploying"'
        Set-Content -Path (Join-Path $files 'Tools.psd1')  -Value '@{ ModuleVersion = "1.0.0" }'
        Set-Content -Path (Join-Path $files 'notes.txt')   -Value 'status: neon grid is live', 'owner: ops', 'grid sync complete'
        Compress-Archive -Path (Join-Path $files 'notes.txt') -DestinationPath (Join-Path $files 'backup.zip')
        [IO.File]::WriteAllBytes((Join-Path $files 'agent.exe'), [byte[]](0x4D, 0x5A))
        if (-not $IsWindows) { chmod +x (Join-Path $files 'agent.exe') }
        try {
            $null = New-Item -ItemType SymbolicLink -Path (Join-Path $files 'latest') -Target (Join-Path $files 'Scripts') -ErrorAction Stop
        }
        catch {
            Write-Host '  (symlink skipped: needs an elevated shell or Developer Mode)'
        }

        # ------------------------------------------------------------------ 1. directory listing
        Show-Stage 'Directory listing: folders, executables, archives, scripts, symlinks' 'Get-ChildItem'
        Get-ChildItem -Path $files | Out-Host

        # ------------------------------------------------------------------ 2. table formatting
        Show-Stage 'Table output: column headers' 'Get-Process | Sort-Object WS -Descending | Select-Object -First 5 | Format-Table'
        Get-Process | Sort-Object WS -Descending | Select-Object -First 5 |
            Format-Table Name, Id, @{ Name = 'WS (MB)'; Expression = { [math]::Round($_.WS / 1MB) } } -AutoSize | Out-Host

        # ------------------------------------------------------------------ 3. output streams
        Show-Stage 'Output streams: warning, verbose, debug' 'Write-Warning / Write-Verbose -Verbose / Write-Debug -Debug'
        Write-Warning 'Disk C: is at 91% capacity'
        Write-Verbose 'Connecting to grid node 07 on port 5986' -Verbose
        Write-Debug 'Token cache hit: 3 of 4 entries valid' -Debug

        # ------------------------------------------------------------------ 4. errors
        Show-Stage 'Errors: concise view, then the detailed error record' 'Get-Item .\missing.cfg ; Get-Error -Newest 1'
        Get-Item -Path (Join-Path $files 'missing.cfg') -ErrorAction Continue
        Get-Error -Newest 1 | Out-String -Stream | Select-Object -First 14 | Out-Host

        # ------------------------------------------------------------------ 5. match highlighting
        Show-Stage 'Search: match highlighting' "Select-String -Path .\notes.txt -Pattern 'grid'"
        Select-String -Path (Join-Path $files 'notes.txt') -Pattern 'grid' | Out-Host

        # ------------------------------------------------------------------ 6. progress bar
        Show-Stage 'Progress bar' 'Write-Progress'
        foreach ($i in 1..50) {
            Write-Progress -Activity 'Syncing neon grid' -Status "Node $i of 50" -PercentComplete ($i * 2)
            Start-Sleep -Milliseconds 40
        }
        Write-Progress -Activity 'Syncing neon grid' -Completed
        Write-Host '  (the bar renders while it runs, then clears)'

        # ------------------------------------------------------------------ 7. git
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
            Write-Warning 'git not found on PATH, skipping the git stages'
            return
        }

        $g = @(
            '-c', 'color.ui=always', '-c', 'user.name=Neon Grid', '-c', 'user.email=neon@grid.local',
            '-c', 'init.defaultBranch=main', '-c', 'core.autocrlf=false', '-c', 'advice.detachedHead=false'
        )
        $origin = Join-Path $root 'origin.git'
        $repo   = Join-Path $root 'repo'

        git @g init -q --bare $origin
        git @g clone -q $origin $repo 2>$null
        Push-Location $repo
        try {
            $lines = 1..16 | ForEach-Object { "Write-Output 'grid node $_ online and reporting telemetry'" }
            Set-Content -Path app.ps1 -Value $lines
            git @g add .
            git @g commit -qm 'init: scaffold grid app'
            git @g push -q origin main 2>$null

            # Twelve parallel feature branches merged at once = a wide, multi-colored graph
            $branches = 'alpha', 'bravo', 'charlie', 'delta', 'echo', 'foxtrot', 'golf', 'hotel', 'india', 'juliet', 'kilo', 'lima'
            foreach ($b in $branches) {
                git @g checkout -q -b $b main
                Set-Content -Path "$b.txt" -Value "feature $b"
                git @g add .
                git @g commit -qm "feat: add $b module"
            }
            git @g checkout -q main
            git @g merge -q --no-ff -m 'merge: octopus of all feature branches' @branches | Out-Null
            git @g tag v1.0.0
            git @g branch -q -D @($branches[2..($branches.Count - 1)])

            # Changes: moved block (unstaged), modified + staged file, untracked file
            $moved = $lines[0..3]
            Set-Content -Path app.ps1 -Value ($lines[4..15] + $moved)
            Add-Content -Path alpha.txt -Value 'hotfix applied'
            git @g add alpha.txt
            Set-Content -Path scratch.log -Value 'temp'

            Show-Stage 'git status: staged, unstaged, untracked' 'git status'
            git @g status

            Show-Stage 'git branch: current branch, upstream tracking' 'git branch -vv'
            git @g branch -vv

            Show-Stage 'git log: graph lanes, hashes, HEAD, branches, tags, remotes' 'git log --graph --oneline --decorate --all'
            git @g log --graph --oneline --decorate --all

            Show-Stage 'git diff: hunks, deletions, additions, moved code' 'git diff --color-moved=zebra'
            git @g diff --color-moved=zebra
        }
        finally {
            Pop-Location
        }
    }
    finally {
        Write-Host ''
        Write-Host ('=' * 78)
        Write-Host '  BONUS: syntax highlighting + selection (type it, do NOT press Enter)'
        Write-Host ('=' * 78)
        Write-Host '  foreach ($f in Get-ChildItem -Path "C:\Temp" -Filter *.log) { if ($f.Length -gt 1024) { $f.Name } } # big logs'
        Write-Host '  Then press Shift+Home to select the line.'
        Write-Host ''

        if ($KeepSandbox) {
            Write-Host "  Sandbox kept at: $root"
        }
        else {
            Remove-Item -Path $root -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Invoke-ColorTour @args
