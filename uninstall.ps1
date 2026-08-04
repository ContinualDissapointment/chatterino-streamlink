<#
.SYNOPSIS
    Removes the streamlink: URI handler and the Chatterino command it installed.
#>
[CmdletBinding()]
param(
    [string]$CommandName = "/sl"
)

$ErrorActionPreference = "Stop"
$InstallDir = Join-Path $env:LOCALAPPDATA "StreamlinkURI"

function Ok($msg) { Write-Host "  ok  $msg" -ForegroundColor Green }

Write-Host "`nchatterino-streamlink uninstaller`n" -ForegroundColor Cyan

if (Test-Path $InstallDir) {
    Remove-Item $InstallDir -Recurse -Force
    Ok "removed $InstallDir"
} else {
    Ok "nothing at $InstallDir"
}

if (Test-Path "HKCU:\Software\Classes\streamlink") {
    Remove-Item "HKCU:\Software\Classes\streamlink" -Recurse -Force
    Ok "unregistered streamlink: URI scheme"
} else {
    Ok "streamlink: scheme was not registered"
}

$cmdFile = Join-Path $env:APPDATA "Chatterino2\Settings\commands.json"
if (Test-Path $cmdFile) {
    if (Get-Process chatterino -ErrorAction SilentlyContinue) {
        Write-Host "  --  Chatterino is running; close it or it will rewrite commands.json on exit." -ForegroundColor Yellow
    }
    $j = Get-Content $cmdFile -Raw | ConvertFrom-Json
    $kept = @($j.commands | Where-Object { $_.name -ne $CommandName })
    $payload = [PSCustomObject]@{ commands = $kept }
    [IO.File]::WriteAllText($cmdFile, ($payload | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
    Ok "removed $CommandName from Chatterino ($($kept.Count) command(s) left)"
}

Write-Host "`nDone.`n" -ForegroundColor Cyan
