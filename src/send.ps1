# Run by Task Scheduler when a reminder is due. Retries for half an hour when PhoneBox is closed.
param([string]$Id)
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
if ($Id -notmatch '^[0-9a-f]{32}$') { exit 1 }
$file = Join-Path $Pending "$Id.json"
$first = $false
$mutex = New-Object Threading.Mutex($true, "PhoneBoxReminders$Id", [ref]$first)
if (-not $first) { exit }
if (-not (Test-Path $file)) { exit }
$r = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
if ($r.alarm) {
  if (-not $r.ringing) { $r.ringing = $true; $r | ConvertTo-Json | Set-Content $file -Encoding UTF8 }
  # every minute until the alarm is stopped (its file is gone)
  while (Test-Path $file) {
    try {
      $r = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
      Send-Api 'notify' @{ title = ([char]0x23F0 + ' ' + ($T.due -f ([datetime]$r.at).ToString('HH:mm'))); text = $r.text; level = 'error'; wake = $true; vibrate = $true; seconds = 55; page = $PageId; countdown = 0 }
    } catch {}
    for ($s = 0; $s -lt 60 -and (Test-Path $file); $s++) { Start-Sleep 1 }
  }
  exit
}
for ($i = 0; $i -lt 60; $i++) {
  if (-not (Test-Path $file)) { break }
  $r = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json
  try {
    Send-Api 'notify' @{ title = ($T.due -f ([datetime]$r.at).ToString('HH:mm')); text = $r.text; level = 'warn'; wake = $true; vibrate = $true; seconds = 60 }
    Remove-Item $file
    break
  } catch { Start-Sleep 30 }
}
Remove-Reminder $Id
