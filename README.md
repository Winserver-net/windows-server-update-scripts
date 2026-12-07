# Windows Server Update Scripts (PowerShell + AI Briefing)

PowerShell scripts to **check, schedule and roll back Windows Server updates**, plus a daily **AI briefing** that tells you in plain English which updates matter and which actively exploited vulnerabilities affect your server.

Full step-by-step guide: **[How to Manage Windows Server Updates Safely (PowerShell + AI)](https://www.winserver.net/blog/microsoft-code-red-patchpocalypse-windows-server-updates-ai/)**

## What's in this repository

| Script | What it does | Changes your server? |
|---|---|---|
| `1-check-updates.ps1` | Lists recent and pending updates, and whether a restart is needed | No |
| `2-set-update-schedule.ps1` | Sets the day and hour updates install and the server restarts, or switches to download-only | Yes |
| `3-ai-update-briefing.ps1` | Combines this server's pending updates with Microsoft's list of **actively exploited** flaws, asks Claude for a short briefing, saves it and can post it to Slack, Discord or Teams. **Never installs anything** | No |
| `4-set-api-key.ps1` | Stores your Anthropic API key securely (hidden input, checked before saving) | Yes (setting only) |
| `5-schedule-ai-briefing.ps1` | Runs the AI briefing every morning as a scheduled task | Yes |
| `6-rollback-update.ps1` | Removes a monthly cumulative update that broke something (DISM), with confirmation | Yes |

## Requirements

- Windows Server 2016 or later (also works on Windows 10/11)
- **Windows PowerShell as Administrator**
- For the AI briefing: an **Anthropic API key** from the [Anthropic Console](https://console.anthropic.com/). A daily briefing uses very little; check Anthropic's pricing page for current rates

## Quick start

Click **Code → Download ZIP** and extract it. Open **PowerShell as Administrator** in the `scripts` folder:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

# 1. See where you stand
.\1-check-updates.ps1

# 2. Install updates on a schedule you choose (Sundays at 3:00 by default)
.\2-set-update-schedule.ps1 -Day 1 -Hour 3
```

Day: `0` every day, `1` Sunday, `2` Monday … `7` Saturday.

## Daily AI update briefing

1. Open `3-ai-update-briefing.ps1` in Notepad and describe your server in `$ServerRole` (e.g. `"Windows Server running IIS websites and SQL Server"`). Optionally set `$WebhookType` and `$WebhookUrl` for Slack, Discord or Teams.
2. Store your API key and schedule the briefing:

```powershell
.\4-set-api-key.ps1
.\5-schedule-ai-briefing.ps1 -At 9am -RunNow
```

Briefings are saved in `C:\Scripts\update-reports`. Each file ends with the raw data sent to the AI, so you can check its summary against the facts.

**What's sent to the AI:** update names and KB numbers, your Windows version, Microsoft's public list of exploited vulnerabilities and your one-line server description. No files, passwords or personal data.

## If an update breaks something

First check Microsoft's **Windows release health** page for your Windows Server version: Microsoft often fixes known problems automatically or with an emergency update within days. If you still need to roll back:

```powershell
.\6-rollback-update.ps1 -List   # see installed cumulative updates
.\6-rollback-update.ps1         # choose one to remove
```

The script offers to switch Windows Update to download-only, so the update doesn't reinstall straight away. When Microsoft has fixed the problem:

```powershell
.\2-set-update-schedule.ps1 -Mode Scheduled
```

**Removing an update also removes its security fixes.** Treat it as a short-term measure.

## Why not let AI install updates by itself?

AI is good at summarizing, but it can misjudge risk and doesn't know about problems Microsoft hasn't published yet. These scripts keep a person in the loop: the AI briefs you, updates install on your schedule, and you pause them when a known issue affects your server.

## Troubleshooting

| Problem | Fix |
|---|---|
| "Running scripts is disabled on this system" | Run `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force` in the same window |
| "ANTHROPIC_API_KEY is not set" | Run `4-set-api-key.ps1` |
| The briefing task runs but no file appears | Check `Get-ScheduledTaskInfo -TaskName 'AI update briefing'` and run `3-ai-update-briefing.ps1` by hand to see the error |
| "Exploited" list is empty | Microsoft's data couldn't be reached, or nothing is marked as exploited yet this month. The script also checks last month |
| `wusa /uninstall` doesn't work | Expected for current monthly updates. Use `6-rollback-update.ps1` |

## License

[MIT](LICENSE). Provided as-is, without warranty. Test on a non-production server first.

---

Maintained by [Winserver](https://www.winserver.net/), Windows VPS hosting in Osaka, Japan. More scripts: [github.com/Winserver-net](https://github.com/Winserver-net)
