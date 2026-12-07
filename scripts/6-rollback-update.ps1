<#
.SYNOPSIS
  Removes a monthly cumulative update that broke something, using DISM.
  (wusa /uninstall doesn't work on current monthly updates.)

.EXAMPLE
  .\6-rollback-update.ps1 -List    # only show the installed cumulative updates
  .\6-rollback-update.ps1          # choose one to remove, with confirmation

.NOTES
  Removing an update also removes its security fixes. Use it as a short-term fix:
  first check Microsoft's "Windows release health" page, because Microsoft often
  fixes known problems automatically (Known Issue Rollback) or with an emergency update.
  Run in Windows PowerShell as Administrator.
#>
param(
    [switch]$List
)
$ErrorActionPreference = 'Stop'

Write-Host 'Looking for installed cumulative updates (this can take a minute)...'
$packages = @(Get-WindowsPackage -Online | Where-Object PackageName -like '*RollupFix*' |
    Sort-Object InstallTime -Descending)
if ($packages.Count -eq 0) { Write-Host 'No cumulative update packages found.'; return }

for ($i = 0; $i -lt $packages.Count; $i++) {
    '{0}. {1}   installed {2}' -f ($i + 1), $packages[$i].PackageName, $packages[$i].InstallTime
}
if ($List) { return }

Write-Host ''
$choice = Read-Host 'Number of the update to remove (usually 1, the newest), or press Enter to cancel'
if (-not $choice) { Write-Host 'Cancelled.'; return }
$index = 0
if (-not [int]::TryParse($choice, [ref]$index) -or $index -lt 1 -or $index -gt $packages.Count) {
    throw "Please enter a number from 1 to $($packages.Count)."
}
$package = $packages[$index - 1]

Write-Warning "This removes $($package.PackageName) and the security fixes it contains."
if ((Read-Host 'Type YES to continue') -cne 'YES') { Write-Host 'Cancelled.'; return }

Remove-WindowsPackage -Online -PackageName $package.PackageName -NoRestart | Out-Null
Write-Host 'Update removed. A restart is needed to finish.' -ForegroundColor Green

# Stop Windows Update installing it again straight away
$schedule = Join-Path $PSScriptRoot '2-set-update-schedule.ps1'
if ((Test-Path $schedule) -and (Read-Host 'Switch Windows Update to download-only until Microsoft fixes the problem? (Y/N)') -eq 'Y') {
    & $schedule -Mode NotifyOnly
    Write-Host 'When the problem is fixed, switch back with: .\2-set-update-schedule.ps1 -Mode Scheduled'
}

if ((Read-Host 'Restart now? (Y/N)') -eq 'Y') { Restart-Computer }
else { Write-Host 'Remember to restart soon: Restart-Computer' }
