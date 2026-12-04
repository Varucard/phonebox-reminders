# The same reminders, as a command:
#   remind 25m "Call John"          remind !10:00 "Meeting"        remind !3 10:00 "Meeting"
#   remind list | edit 1 [time] [text] | delete 1 | stop | snooze [minutes]
$Words = @($args | ForEach-Object { [string]$_ })
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$line = ($Words -join ' ').Trim()
function Show-All {
  $i = 0
  $all = @(Get-Reminders)
  if (-not $all.Count) { return $T.none }
  foreach ($r in $all) { $i++; '{0}. {1}  {2}{3}' -f $i, ([datetime]$r.at).ToString($T.date), $(if ($r.ringing) { '[!!] ' } elseif ($r.alarm) { '[!] ' }), $r.text }
}
function Pick([int]$n) { $all = @(Get-Reminders); if ($n -lt 1 -or $n -gt $all.Count) { throw ($T.noNumber -f $n) }; $all[$n - 1] }
try {
  if (-not $line -or $line -match '^(list|lista)$') { Show-All; exit 0 }
  if ($line -match '^(stop|apagar)$') {
    $n = 0; foreach ($r in @(Get-Reminders | Where-Object ringing)) { Remove-Reminder $r.id; $n++ }
    if ($n) { $T.stopped } else { $T.quiet }
  } elseif ($line -match '^(?:snooze|aplazar)(?:\s+(\d{1,4}))?$') {
    $at = Invoke-Snooze $(if ($matches[1]) { [int]$matches[1] } else { 5 })
    if ($at) { $T.snoozed -f $at.ToString('HH:mm') } else { $T.quiet }
  } elseif ($line -match '^(?:delete|borrar)\s+(\d{1,3})$') {
    $r = Pick ([int]$matches[1]); Remove-Reminder $r.id; $T.deleted -f $r.text
  } elseif ($line -match '^(?:edit|editar)\s+(\d{1,3})\s+(.+)$') {
    $rest = $matches[2]; $r = Pick ([int]$matches[1]); $text = $r.text; $when = $null
    if ($rest -match "^($WhenPattern)(?:\s+(.+))?$") { $when = $matches[1]; if ($matches[2]) { $text = $matches[2] } } else { $text = $rest }
    if ($when) { $null = New-Reminder $when $text ([bool]$r.alarm) ([int]$r.tone); Remove-Reminder $r.id }
    else { $r.text = $text; $r | ConvertTo-Json | Set-Content (Join-Path $Pending "$($r.id).json") -Encoding UTF8 }
    $T.changed -f $text
  } elseif ($line -match "^!([1-5])\s+($WhenPattern)\s+(.+)$") {
    $text = $matches[3]; $at = New-Reminder $matches[2] $text $true ([int]$matches[1]); '{0} - {1}' -f $at.ToString($T.date), $text
  } elseif ($line -match "^(!?)\s*($WhenPattern)\s+(.+)$") {
    $alarm = [bool]$matches[1]; $text = $matches[3]; $at = New-Reminder $matches[2] $text $alarm 0; '{0} - {1}' -f $at.ToString($T.date), $text
  } else { throw $T.unclear }
} catch { $_.Exception.Message; exit 1 }
