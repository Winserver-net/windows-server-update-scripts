# Windows Update status report. Changes nothing.
# Run in Windows PowerShell as Administrator.

"=== Last 10 installed updates ==="
Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 10 HotFixID, Description, InstalledOn | Format-Table -AutoSize

"=== Updates waiting to be installed (this can take a minute) ==="
$searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
$pending = $searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Software'").Updates
if ($pending.Count -eq 0) {
    "None. This server is up to date."
} else {
    $pending | ForEach-Object {
        [pscustomobject]@{
            KB       = "KB" + (@($_.KBArticleIDs) -join ",KB")
            Severity = $_.MsrcSeverity
            Title    = $_.Title
        }
    } | Format-Table -AutoSize -Wrap
}

"=== Restart needed? ==="
$restart = (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired") -or
           (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending")
if ($restart) { "YES: updates are waiting for a restart to finish installing." } else { "No restart pending." }

"=== Update schedule set by policy ==="
$au = Get-ItemProperty "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" -ErrorAction SilentlyContinue
if ($au) {
    $days = "Every day", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
    "Mode: AUOptions=$($au.AUOptions)  (4 = install on schedule, 3 = download and notify, 2 = notify only)"
    if ($null -ne $au.ScheduledInstallDay) { "Install day: $($days[$au.ScheduledInstallDay])  Time: $($au.ScheduledInstallTime):00" }
} else {
    "No schedule policy set: Windows uses its default automatic behavior."
}
