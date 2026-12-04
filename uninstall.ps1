# Undoes install.ps1: the page, the pushed values, the scheduled tasks, the startup shortcut and the files.
$ErrorActionPreference = 'Stop'
$dest = Join-Path $env:LOCALAPPDATA 'PhoneBoxReminders'
if (-not (Test-Path (Join-Path $dest 'common.ps1'))) { 'Not installed.'; exit }
. (Join-Path $dest 'common.ps1')
$s = Get-Settings   # PhoneBox must be running; nothing is removed when it is not
$mine = [regex]::Escape($dest)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match "$mine\\(watch|send|window|snooze)\.ps1" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
if (($s.config.pages | Where-Object id -eq $PageId) -or ($s.config.shortcuts | Where-Object { $_.id -in $ShortcutId, $ToneId, $SnoozeId })) {
  foreach ($id in $ShortcutId, $ToneId, $SnoozeId) { try { Invoke-RestMethod "$Api/settings/shortcut-icon?id=$id" -Method Delete -Headers @{ 'X-Config-Version' = (Get-Settings).version } | Out-Null } catch {} }
  $s = Get-Settings
  $s.config.shortcuts = @($s.config.shortcuts | Where-Object { $_.id -notin $ShortcutId, $ToneId, $SnoozeId })
  $s.config.pages = @($s.config.pages | Where-Object id -ne $PageId)
  Save-Settings $s
}
foreach ($k in $PushKey, "$PushKey-examples", "$PushKey-alarm") { try { Invoke-RestMethod "$Api/push/$k" -Method Delete | Out-Null } catch {} }
Get-ScheduledTask -TaskPath $TaskPath -ErrorAction SilentlyContinue | Unregister-ScheduledTask -Confirm:$false
try { $f = New-Object -ComObject Schedule.Service; $f.Connect(); $f.GetFolder('\').DeleteFolder($TaskPath.Trim('\'), 0) } catch {}
Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) 'PhoneBox Reminders.lnk') -ErrorAction SilentlyContinue
Remove-Item (Join-Path ([Environment]::GetFolderPath('Desktop')) 'PhoneBox Reminders.lnk') -ErrorAction SilentlyContinue
Remove-Item $dest -Recurse -Force
'Removed.'
