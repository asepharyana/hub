<#
.SYNOPSIS
    Windows uninstaller for hub.

.DESCRIPTION
    Removes the optional "hub" Scheduled Task, deletes hub.exe and bundled assets
    from InstallDir, removes InstallDir from User PATH, and preserves %APPDATA%\hub unless
    -PurgeData is set.
#>

[CmdletBinding()]
param(
    [string]$InstallDir = $(if ($env:HUB_INSTALL_DIR) { $env:HUB_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "hub\bin" }),
    [string]$DataDir = $(if ($env:DATA_DIR) { $env:DATA_DIR } else { Join-Path $env:APPDATA "hub" }),
    [switch]$PurgeData,
    [switch]$DryRun,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

function Write-Info {
    param([string]$Message)
    Write-Host "[hub] $Message"
}

if ($Help) {
    @"
Usage: uninstall.ps1 [OPTIONS]

Uninstall hub.exe, bundled assets, and optional Windows Scheduled Task.
User data (%APPDATA%\hub) is preserved unless -PurgeData is specified.

Parameters:
  -InstallDir <PATH>   Install directory [default: %LOCALAPPDATA%\hub\bin]
  -DataDir <PATH>      Data directory to delete when -PurgeData is set [default: %APPDATA%\hub]
  -PurgeData           Also delete hub data directory
  -DryRun              Print actions without removing files
  -Help                Show this help
"@ | Write-Host
    exit 0
}

$taskName = "hub"
try {
    $existingTask = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($existingTask) {
        if ($DryRun) {
            Write-Info "[dry-run] Would unregister Scheduled Task '$taskName'"
        } else {
            Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
            Write-Info "Removed Scheduled Task '$taskName'"
        }
    }
} catch {
    # ScheduledTasks module unavailable or no permission.
}

foreach ($item in @("hub.exe", "public", "resources", "database", "config", "sql", "profiles", "fastvpnrelay.toml", "scrape_media.py", ".env.example", "CHANGELOG.md", "README.md", "LICENSE.md")) {
    $targetPath = Join-Path $InstallDir $item
    if (Test-Path -LiteralPath $targetPath) {
        if ($DryRun) {
            Write-Info "[dry-run] Would remove: $targetPath"
        } else {
            Remove-Item -LiteralPath $targetPath -Recurse -Force
            Write-Info "Removed: $targetPath"
        }
    }
}

$normDir = $InstallDir.TrimEnd('\')
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath) {
    $kept = @()
    $changed = $false
    foreach ($seg in ($userPath -split ';')) {
        if (-not $seg -or $seg.Trim() -eq "") { continue }
        if ($seg.Trim().TrimEnd('\').Equals($normDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            $changed = $true
        } else {
            $kept += $seg
        }
    }
    if ($changed) {
        if ($DryRun) {
            Write-Info "[dry-run] Would remove '$normDir' from User PATH"
        } else {
            [Environment]::SetEnvironmentVariable("Path", ($kept -join ';'), "User")
            Write-Info "Removed '$normDir' from User PATH"
        }
    }
}

if ($PurgeData) {
    if (Test-Path -LiteralPath $DataDir) {
        if ($DryRun) {
            Write-Info "[dry-run] Would delete data directory: $DataDir"
        } else {
            Remove-Item -LiteralPath $DataDir -Recurse -Force
            Write-Info "Deleted data directory: $DataDir"
        }
    }
} else {
    Write-Info "Data directory preserved at: $DataDir (pass -PurgeData to delete)"
}

Write-Info "Uninstall complete."
