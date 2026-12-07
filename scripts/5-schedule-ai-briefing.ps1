<#
.SYNOPSIS
  Copies the AI update briefing to C:\Scripts and runs it every morning as a scheduled task.

.EXAMPLE
  .\5-schedule-ai-briefing.ps1               # every day at 9:00
  .\5-schedule-ai-briefing.ps1 -At 7am -RunNow

.NOTES
  Before scheduling, set $ServerRole (and optionally the webhook) at the top of
  3-ai-update-briefing.ps1, and store your API key with 4-set-api-key.ps1.
  Run in Windows PowerShell as Administrator.
#>
param(
    [datetime]$At = '9:00',
    [switch]$RunNow,   # run once immediately to test
    [switch]$Force     # replace C:\Scripts\ai-update-briefing.ps1 if it already exists
)
$ErrorActionPreference = 'Stop'
$Target   = 'C:\Scripts\ai-update-briefing.ps1'
$TaskName = 'AI update briefing'

if (-not [Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY', 'Machine')) {
    throw 'ANTHROPIC_API_KEY is not set. Run 4-set-api-key.ps1 first.'
}

New-Item -ItemType Directory -Force -Path C:\Scripts | Out-Null
if ((Test-Path $Target) -and -not $Force) {
    Write-Host "Kept your existing $Target (use -Force to replace it)."
} else {
    Copy-Item (Join-Path $PSScriptRoot '3-ai-update-briefing.ps1') $Target -Force
    Write-Host "Copied the briefing script to $Target"
}

$action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Target`""
$trigger   = New-ScheduledTaskTrigger -Daily -At $At
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Force | Out-Null
Write-Host "Scheduled '$TaskName' every day at $($At.ToString('HH:mm'))." -ForegroundColor Green

if ($RunNow) {
    Start-ScheduledTask -TaskName $TaskName
    Write-Host 'Running a test briefing now (this takes up to a minute)...'
    $deadline = (Get-Date).AddMinutes(2)
    do { Start-Sleep -Seconds 5 } while ((Get-ScheduledTask -TaskName $TaskName).State -eq 'Running' -and (Get-Date) -lt $deadline)
    $latest = Get-ChildItem 'C:\Scripts\update-reports' -Filter 'briefing-*.txt' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime | Select-Object -Last 1
    if ($latest) { Get-Content $latest.FullName -TotalCount 25 }
    else { Write-Warning "No briefing yet. Check: Get-ScheduledTaskInfo -TaskName '$TaskName' (LastTaskResult)" }
}
