# Reads the note on the Reminders page and keeps the list up to date. Runs in the background.
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
$first = $false
$mutex = New-Object Threading.Mutex($true, 'PhoneBoxRemindersAddon', [ref]$first)
if (-not $first) { exit }
function Say($text, $level) { try { Send-Api 'notify' @{ title = $T.title; text = $text; level = $level; seconds = 8 } } catch {} }
function Read-Note {
  $s = Get-Settings
  $w = ($s.config.pages | Where-Object id -eq $PageId).widgets | Where-Object id -eq 'note'
  $note = [string]$w.options.text
  if (-not $w -or -not $note.Trim() -or $note -eq $script:failedNote) { return }
  $todo = @(); $bad = @(); $why = ''; $all = @(Get-Reminders)
  foreach ($line in ($note -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
    try {
      if ($line -match '^(delete|borrar|edit|editar)\s+(\d{1,3})(?:\s+(.+))?$') {
        $verb = $matches[1]; $n = [int]$matches[2]; $rest = $matches[3]; $edit = $verb -like 'edit*'   # -match would replace $matches
        if ([bool]$rest -ne $edit) { throw $T.unclear }
        if ($n -lt 1 -or $n -gt $all.Count) { throw ($T.noNumber -f $n) }
        $x = @{ id = $all[$n - 1].id; text = $all[$n - 1].text; alarm = [bool]$all[$n - 1].alarm; tone = [int]$all[$n - 1].tone; do = 'delete' }
        if ($edit) {
          $x.do = 'edit'
          if ($rest -match "^($WhenPattern)(?:\s+(.+))?$") { $x.when = $matches[1]; if ($matches[2]) { $x.text = $matches[2] }; $null = Read-When $x.when } else { $x.text = $rest }
        }
        $todo += $x
      } elseif ($line -match '^(?:snooze|aplazar)(?:\s+(\d{1,4}))?$') {
        $x = @{ do = 'snooze'; minutes = $(if ($matches[1]) { [int]$matches[1] } else { 5 }); text = $line }
        if ($x.minutes -lt 1 -or $x.minutes -gt 1440) { throw $T.min }
        $todo += $x
      } elseif ($line -match '^(?:tone|tono)\s+([1-5])$') {
        $todo += @{ do = 'tone'; tone = [int]$matches[1]; text = $line }
      } elseif ($line -match "^!([1-5])\s+($WhenPattern)\s+(.+)$") {
        $x = @{ do = 'new'; alarm = $true; tone = [int]$matches[1]; when = $matches[2]; text = $matches[3] }; $null = Read-When $x.when; $todo += $x
      } elseif ($line -match "^(!?)\s*($WhenPattern)\s+(.+)$") {
        $x = @{ do = 'new'; alarm = [bool]$matches[1]; when = $matches[2]; text = $matches[3] }; $null = Read-When $x.when; $todo += $x
      } else { throw $T.unclear }
    } catch { $bad += $line; $why = $_.Exception.Message }
  }
  # the note is cleared first: if that fails nothing has been done, and it is tried again without duplicates
  $left = $bad -join "`n"
  if ($todo.Count) { Invoke-RestMethod ("$Api/widget/$PageId/note/note?text=" + [uri]::EscapeDataString($left) + "&version=$($s.version)") -Method Post -TimeoutSec 10 | Out-Null }
  $script:failedNote = if (-not $bad.Count) { $null } elseif ($todo.Count) { $left } else { $note }
  foreach ($x in $todo) {
    try {
      if ($x.do -eq 'new') { $at = New-Reminder $x.when $x.text $x.alarm $x.tone; Say ($at.ToString($T.date) + ' - ' + $x.text) 'ok' }
      elseif ($x.do -eq 'tone') { Set-Content (Join-Path $Base 'tone.txt') $x.tone -Encoding ASCII; Send-Api "push/$PushKey-alarm" @{ value = 'try'; unit = [string]$x.tone; sub = [guid]::NewGuid().ToString('N') }; Say ($T.tone -f $x.tone) 'ok' }
      elseif ($x.do -eq 'snooze') { $at = Invoke-Snooze $x.minutes; Say $(if ($at) { $T.snoozed -f $at.ToString('HH:mm') } else { $T.quiet }) 'ok' }
      elseif ($x.do -eq 'delete') { Remove-Reminder $x.id; Say ($T.deleted -f $x.text) 'ok' }
      else {
        $file = Join-Path $Pending "$($x.id).json"
        if (-not (Test-Path $file)) { throw $T.gone }
        if ($x.when) { $null = New-Reminder $x.when $x.text $x.alarm $x.tone; Remove-Reminder $x.id }
        else { $o = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json; $o.text = $x.text; $o | ConvertTo-Json | Set-Content $file -Encoding UTF8 }
        $script:stamp = $null
        Say ($T.changed -f $x.text) 'ok'
      }
    } catch { Say ($T.failed -f $x.text) 'error' }
  }
  if ($why) { Say $why 'error' }
}
function Show-List {
  $i = 0
  $items = @(Get-Reminders | Select-Object -First 30 | ForEach-Object { $i++; @{ label = "$i. $(if ($_.alarm) { [char]0x23F0 + ' ' })$($_.text)"; value = ([datetime]$_.at).ToString($T.date) } })
  $n = $i
  if (-not $n) { $items = @(@{ label = $T.none; value = '' }) }
  Send-Api "push/$PushKey" @{ title = $T.pending; value = $n; items = $items }
  $ring = @(Get-Reminders | Where-Object ringing) | Select-Object -First 1
  $tone = if ($ring -and $ring.tone) { $ring.tone } else { Get-Tone }
  Send-Api "push/$PushKey-alarm" @{ value = $(if ($ring) { 'ringing' } else { 'quiet' }); unit = [string]$tone }
  Send-Api "push/$PushKey-examples" @{ title = $T.examples; items = @($T.ex | ForEach-Object { @{ label = $_[0]; value = $_[1] } }) }
}
$config = Join-Path $env:APPDATA 'PhoneBox\config.json'
$seen = ''; $script:stamp = $null; $script:failedNote = $null; $last = Get-Date 0
# an alarm that was ringing when the computer restarted rings again
foreach ($r in @(Get-Reminders | Where-Object ringing)) { Start-Process wscript.exe -ArgumentList ('"{0}" send {1}' -f (Join-Path $Base 'hidden.vbs'), $r.id) }
while ($true) {
  try {
    $m = [string](Get-Item $config).LastWriteTimeUtc.Ticks
    if ($m -ne $seen) { Read-Note; $seen = $m }
    $f = 'x' + ((Get-ChildItem $Pending -Filter *.json -ErrorAction SilentlyContinue | ForEach-Object { $_.Name + $_.LastWriteTimeUtc.Ticks }) -join ',')
    if ($f -ne $script:stamp -or $last -lt (Get-Date).AddMinutes(-5)) { Show-List; $script:stamp = $f; $last = Get-Date }
  } catch {}
  Start-Sleep 2
}
