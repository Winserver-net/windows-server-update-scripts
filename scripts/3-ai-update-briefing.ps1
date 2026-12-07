# AI update briefing: checks this server's pending updates and Microsoft's list of
# actively exploited flaws, asks Claude for a plain-language summary, saves it
# and (optionally) sends it to Slack, Discord or Microsoft Teams.
# It never installs anything. Save as C:\Scripts\ai-update-briefing.ps1
# Requires: an Anthropic API key (store it with 4-set-api-key.ps1).

# ---------------- Settings ----------------
$Model       = "claude-sonnet-5-5"   # or "claude-haiku-5-5" for lower cost
$ServerRole  = "Windows Server running IIS websites and SQL Server"   # describe your server
$ReportDir   = "C:\Scripts\update-reports"
$WebhookType = ""                    # "slack", "discord", "teams", or "" for none
$WebhookUrl  = ""                    # your webhook address
# ------------------------------------------

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
New-Item -ItemType Directory -Force -Path $ReportDir | Out-Null
$apiKey = [Environment]::GetEnvironmentVariable("ANTHROPIC_API_KEY", "Machine")
if (-not $apiKey) { throw "ANTHROPIC_API_KEY is not set. See the article for how to store it." }

# 1. Updates waiting on this server
$searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
$pending = @($searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Software'").Updates | ForEach-Object {
    "- KB$(@($_.KBArticleIDs) -join ',KB') | severity: $($_.MsrcSeverity) | $($_.Title)"
})
if ($pending.Count -eq 0) { $pending = @("- None") }

$restart = (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired") -or
           (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending")
$recent = Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 5 |
    ForEach-Object { "- $($_.HotFixID) installed $($_.InstalledOn)" }
$os = (Get-CimInstance Win32_OperatingSystem)

# 2. Flaws Microsoft marks as actively exploited this month (falls back to last month)
$culture = [Globalization.CultureInfo]::InvariantCulture
$exploited = @()
foreach ($offset in 0, -1) {
    $id = (Get-Date).AddMonths($offset).ToString("yyyy-MMM", $culture)
    try {
        $doc = Invoke-RestMethod -Uri "https://api.msrc.microsoft.com/cvrf/v3.0/cvrf/$id" -Headers @{ Accept = "application/json" }
        $exploited = @($doc.Vulnerability | Where-Object {
            $_.Threats | Where-Object { $_.Description.Value -like "*Exploited:Yes*" }
        } | ForEach-Object { "- $($_.CVE): $($_.Title.Value)" })
        $msrcMonth = $id
        break
    } catch { continue }
}
if ($exploited.Count -eq 0) { $exploited = @("- None listed (or Microsoft's data could not be reached)") }

# 3. Ask Claude for a summary, using only the facts above
$prompt = @"
You are helping the administrator of a $ServerRole.
Operating system: $($os.Caption) (build $($os.BuildNumber)).
Restart pending: $restart

Updates waiting to be installed on this server:
$($pending -join "`n")

Five most recently installed updates:
$($recent -join "`n")

Vulnerabilities Microsoft marks as actively exploited in its $msrcMonth security release:
$($exploited -join "`n")

Write a short briefing (under 200 words) in plain English:
1. Overall urgency: Install soon / Install at the next scheduled time / Nothing to do.
2. Which waiting updates matter most for this server, and why.
3. Which exploited vulnerabilities are relevant to Windows Server, if any.
4. A reminder to check Microsoft's Windows release health page for known issues before installing.
Use only the information above. If something is unclear, say so instead of guessing.
"@

$body = @{
    model      = $Model
    max_tokens = 800
    messages   = @(@{ role = "user"; content = $prompt })
} | ConvertTo-Json -Depth 5

$response = Invoke-RestMethod -Uri "https://api.anthropic.com/v1/messages" -Method Post `
    -Headers @{ "x-api-key" = $apiKey; "anthropic-version" = "2023-06-01" } `
    -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($body))
$summary = $response.content[0].text

# 4. Save the report
$report = "Update briefing for $env:COMPUTERNAME - $(Get-Date -Format 'yyyy-MM-dd HH:mm')`n`n$summary`n`n--- Raw data ---`n$prompt"
$file = Join-Path $ReportDir "briefing-$(Get-Date -Format 'yyyy-MM-dd').txt"
Set-Content -Path $file -Value $report -Encoding UTF8

# 5. Send it (optional)
$message = "Update briefing for ${env:COMPUTERNAME}:`n$summary"
switch ($WebhookType) {
    "slack"   { $payload = @{ text = $message } }
    "discord" { $payload = @{ content = $message.Substring(0, [Math]::Min(1900, $message.Length)) } }
    "teams"   { $payload = @{ type = "message"; attachments = @(@{
                    contentType = "application/vnd.microsoft.card.adaptive"
                    content = @{ type = "AdaptiveCard"; version = "1.4"
                                 body = @(@{ type = "TextBlock"; text = $message; wrap = $true }) } }) } }
    default   { $payload = $null }
}
if ($payload) {
    Invoke-RestMethod -Uri $WebhookUrl -Method Post -ContentType "application/json; charset=utf-8" `
        -Body ([Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 8)))
}

"Briefing saved to $file"
