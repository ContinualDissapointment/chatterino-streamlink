<#
.SYNOPSIS
    Installs the streamlink: URI handler and registers a /sl command in Chatterino.

.DESCRIPTION
    Chatterino cannot do this with a plugin: its Lua API exposes no way to add
    context-menu entries, and the sandbox removes `os` and stubs `io.popen`, so a
    plugin cannot spawn a process either. This works around both by registering a
    custom URI scheme that Windows resolves to a launcher script, and pointing a
    Chatterino custom command at it via /openurl.

    Everything is per-user. No admin rights, no machine-wide changes.

.PARAMETER Quality
    Streamlink quality selector. Accepts a comma-separated fallback list.

.PARAMETER Player
    Path to the media player. Defaults to VLC in its usual location.

.PARAMETER CommandName
    The Chatterino command to create. This doubles as the label shown in the
    right-click "Execute command" submenu, so pick something you'll recognise.

.EXAMPLE
    .\install.ps1
.EXAMPLE
    .\install.ps1 -Quality "720p,best" -CommandName "/vlc"
#>
[CmdletBinding()]
param(
    [string]$Quality     = "best",
    [string]$Player      = "",
    [string]$Streamlink  = "",
    [string]$CommandName = "/sl"
)

$ErrorActionPreference = "Stop"
$InstallDir = Join-Path $env:LOCALAPPDATA "StreamlinkURI"
$SrcDir     = Join-Path $PSScriptRoot "src"

function Fail($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }
function Ok($msg)   { Write-Host "  ok  $msg" -ForegroundColor Green }
function Info($msg) { Write-Host "      $msg" -ForegroundColor DarkGray }

Write-Host "`nchatterino-streamlink installer`n" -ForegroundColor Cyan

# --- locate streamlink -----------------------------------------------------
if (-not $Streamlink) {
    $cmd = Get-Command streamlink -ErrorAction SilentlyContinue
    if ($cmd) {
        $Streamlink = $cmd.Source
    } else {
        $guess = "$env:ProgramFiles\Streamlink\bin\streamlink.exe"
        if (Test-Path $guess) { $Streamlink = $guess }
    }
}
if (-not $Streamlink -or -not (Test-Path $Streamlink)) {
    Fail "Streamlink not found. Install it from https://streamlink.github.io/ or pass -Streamlink <path>."
}
Ok "streamlink: $Streamlink"

# --- locate player ---------------------------------------------------------
if (-not $Player) {
    $candidates = @(
        "$env:ProgramFiles\VideoLAN\VLC\vlc.exe",
        "${env:ProgramFiles(x86)}\VideoLAN\VLC\vlc.exe"
    )
    $Player = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $Player -or -not (Test-Path $Player)) {
    Fail "VLC not found. Install it, or pass -Player <path to your player>."
}
Ok "player:     $Player"

# --- deploy scripts --------------------------------------------------------
New-Item -ItemType Directory -Force $InstallDir | Out-Null
Copy-Item (Join-Path $SrcDir "sl-open.vbs") (Join-Path $InstallDir "sl-open.vbs") -Force

$cmdBody = Get-Content (Join-Path $SrcDir "sl-open.cmd.template") -Raw
$cmdBody = $cmdBody.Replace("{{STREAMLINK}}", $Streamlink).
                    Replace("{{PLAYER}}",     $Player).
                    Replace("{{QUALITY}}",    $Quality)
[IO.File]::WriteAllText((Join-Path $InstallDir "sl-open.cmd"), $cmdBody, (New-Object Text.UTF8Encoding $false))
Ok "scripts installed to $InstallDir"

# --- register the URI scheme ----------------------------------------------
$root = "HKCU:\Software\Classes\streamlink"
New-Item -Path $root -Force | Out-Null
Set-ItemProperty -Path $root -Name "(Default)"    -Value "URL:Streamlink Protocol"
Set-ItemProperty -Path $root -Name "URL Protocol" -Value ""
$cmdKey = "$root\shell\open\command"
New-Item -Path $cmdKey -Force | Out-Null
Set-ItemProperty -Path $cmdKey -Name "(Default)" -Value ('wscript.exe "' + $InstallDir + '\sl-open.vbs" "%1"')
Ok "registered streamlink: URI scheme (current user)"

# --- register the Chatterino command ---------------------------------------
# Commands live in their own commands.json, NOT in settings.json -- Chatterino's
# CommandController uses a separate settings manager for this file. Writing to
# settings.json silently does nothing: the key is preserved but never loaded.
$c2Dir = Join-Path $env:APPDATA "Chatterino2\Settings"
if (-not (Test-Path $c2Dir)) {
    Write-Host "  --  Chatterino settings folder not found; skipping command registration." -ForegroundColor Yellow
    Info "Run Chatterino once, then re-run this installer."
} else {
    if (Get-Process chatterino -ErrorAction SilentlyContinue) {
        Write-Host "  --  Chatterino is running. Close it and re-run, or it will overwrite this on exit." -ForegroundColor Yellow
    }

    $cmdFile = Join-Path $c2Dir "commands.json"
    $entry = [PSCustomObject]@{
        name                 = $CommandName
        # --no-private is required: if the user has "open links in incognito"
        # enabled, /openurl routes to openLinkIncognito() and throws the URI at
        # the browser instead of letting Windows resolve the scheme.
        func                 = "/openurl --no-private streamlink:{1}"
        showInMsgContextMenu = $true
    }

    $list = @()
    if (Test-Path $cmdFile) {
        try {
            $existing = Get-Content $cmdFile -Raw | ConvertFrom-Json
            if ($existing.commands) { $list = @($existing.commands | Where-Object { $_.name -ne $CommandName }) }
            Copy-Item $cmdFile "$cmdFile.bak" -Force
            Info "backed up existing commands.json -> commands.json.bak"
        } catch {
            Write-Host "  --  commands.json unreadable; writing a fresh one." -ForegroundColor Yellow
        }
    }
    $payload = [PSCustomObject]@{ commands = @($list + $entry) }
    [IO.File]::WriteAllText($cmdFile, ($payload | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
    Ok "registered $CommandName in Chatterino"
}

Write-Host "`nDone. In Chatterino:" -ForegroundColor Cyan
Write-Host "  - select a video URL in chat, right-click, Execute command > $CommandName"
Write-Host "  - or type: $CommandName https://youtu.be/dQw4w9WgXcQ"
Write-Host "`nTroubleshooting log: $InstallDir\last-run.log`n" -ForegroundColor DarkGray
