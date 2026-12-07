<#
.SYNOPSIS
  Sets when Windows installs updates and restarts.

.EXAMPLE
  .\2-set-update-schedule.ps1                         # Sundays at 3:00 (default)
  .\2-set-update-schedule.ps1 -Day 7 -Hour 2          # Saturdays at 2:00
  .\2-set-update-schedule.ps1 -Mode NotifyOnly        # download only; you choose when to install

.NOTES
  Run in Windows PowerShell as Administrator. You can also change the defaults below.
#>
param(
    # "Scheduled" = install automatically at the time below
    # "NotifyOnly" = download, but wait for you to install (use while a bad update is being fixed)
    [ValidateSet("Scheduled", "NotifyOnly")][string]$Mode = "Scheduled",
    [ValidateRange(0, 7)][int]$Day = 1,      # 0 = every day, 1 = Sunday, 2 = Monday ... 7 = Saturday
    [ValidateRange(0, 23)][int]$Hour = 3     # 0-23, in the server's time zone
)

$key = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
New-Item -Path $key -Force | Out-Null
Set-ItemProperty -Path $key -Name NoAutoUpdate -Value 0 -Type DWord

if ($Mode -eq "Scheduled") {
    Set-ItemProperty -Path $key -Name AUOptions -Value 4 -Type DWord
    Set-ItemProperty -Path $key -Name ScheduledInstallDay -Value $Day -Type DWord
    Set-ItemProperty -Path $key -Name ScheduledInstallTime -Value $Hour -Type DWord
    # Restart at the scheduled time (with a 15-minute warning) instead of at a random moment
    Set-ItemProperty -Path $key -Name AlwaysAutoRebootAtScheduledTime -Value 1 -Type DWord
    Set-ItemProperty -Path $key -Name AlwaysAutoRebootAtScheduledTimeMinutes -Value 15 -Type DWord
    $dayName = @("every day", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday")[$Day]
    "Updates will install and the server will restart on $dayName at ${Hour}:00."
} else {
    Set-ItemProperty -Path $key -Name AUOptions -Value 3 -Type DWord
    "Updates will download, but nothing installs until you choose to."
}

Restart-Service wuauserv
