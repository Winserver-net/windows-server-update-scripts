<#
.SYNOPSIS
  Stores your Anthropic API key for the AI update briefing, without it appearing
  on screen or in your PowerShell history.

.NOTES
  Create a key in the Anthropic Console (console.anthropic.com).
  The key is saved as the machine environment variable ANTHROPIC_API_KEY.
  Anyone with administrator access to the server can read it.
  Run in Windows PowerShell as Administrator.
#>
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$secure = Read-Host 'Paste your Anthropic API key (it will not be shown)' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try { $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr).Trim() }
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }

if ($key -notlike 'sk-ant-*') { throw 'That does not look like an Anthropic API key (it should start with sk-ant-).' }

# Check the key works before saving it
try {
    Invoke-RestMethod 'https://api.anthropic.com/v1/models' -Headers @{ 'x-api-key' = $key; 'anthropic-version' = '2023-06-01' } | Out-Null
} catch {
    throw "The key was rejected by Anthropic. Check it in the Anthropic Console. ($($_.Exception.Message))"
}

[Environment]::SetEnvironmentVariable('ANTHROPIC_API_KEY', $key, 'Machine')
Write-Host 'API key checked and saved as ANTHROPIC_API_KEY.' -ForegroundColor Green
Write-Host 'Next: run 5-schedule-ai-briefing.ps1 (or test the briefing with 3-ai-update-briefing.ps1).'
