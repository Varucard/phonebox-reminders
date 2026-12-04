# Shared by the watcher, the sender and the installer.
$Base = Split-Path -Parent $PSCommandPath
$Api = 'http://127.0.0.1:8765/api'
$PageId = 'reminders-addon'
$PushKey = 'reminders-addon'
$ShortcutId = 'reminders-addon-stop'
$ToneId = 'reminders-addon-tone'
$SnoozeId = 'reminders-addon-snooze'
$TaskPath = '\PhoneBoxReminders\'
$Pending = Join-Path $Base 'pending'
$Lang = 'en'
$langFile = Join-Path $Base 'language.txt'
if (Test-Path $langFile) { $Lang = (Get-Content $langFile -Raw).Trim() }
$Text = @{
  en = @{ title = 'Reminders'; pending = 'Pending'; examples = 'Examples'; none = 'Nothing pending'; unclear = 'I did not understand. Write for example: 25m Call John'
    noNumber = 'There is no reminder number {0}.'; noTime = 'That time does not exist.'; noDate = 'That date does not exist.'; past = 'That time has passed.'; min = 'The delay must be from 1 minute to 365 days.'
    changed = 'Changed: {0}'; deleted = 'Deleted: {0}'; failed = 'Could not do it: {0}'; gone = 'already sent'; stop = 'Stop the alarm'; quiet = 'No alarm ringing'; stopped = 'Alarm stopped'; snooze = 'Snooze 5 min'; snoozed = 'Snoozed until {0}'; tone = 'Alarm tone: {0}'; toneKey = 'Alarm tone'; due = 'Reminder {0}'; date = 'MM/dd HH:mm'
    ex = @(@('25m Call John  ·  10:00 Meeting', 'create'), @('!25m Call John  ·  !3 10:00 Meeting', 'alarm'), @('snooze  ·  snooze 10', 'ring again later'), @('tone 3', 'usual tone (1-5)'), @('edit 1 New text  ·  edit 1 15:30', 'change'), @('delete 1', 'remove')) }
  es = @{ title = 'Recordatorios'; pending = 'Pendientes'; examples = 'Ejemplos'; none = 'No hay pendientes'; unclear = 'No entendí. Escribí por ejemplo: 25m Llamar a Juan'
    noNumber = 'No hay un recordatorio número {0}.'; noTime = 'Esa hora no existe.'; noDate = 'Esa fecha no existe.'; past = 'Esa hora ya pasó.'; min = 'El tiempo tiene que ser de 1 minuto a 365 días.'
    changed = 'Cambiado: {0}'; deleted = 'Borrado: {0}'; failed = 'No se pudo: {0}'; gone = 'ya salió'; stop = 'Apagar la alarma'; quiet = 'Ninguna alarma sonando'; stopped = 'Alarma apagada'; snooze = 'Aplazar 5 min'; snoozed = 'Aplazada hasta las {0}'; tone = 'Tono de alarma: {0}'; toneKey = 'Tono de alarma'; due = 'Recordatorio {0}'; date = 'dd/MM HH:mm'
    ex = @(@('25m Llamar a Juan  ·  10:00 Reunión', 'crear'), @('!25m Llamar a Juan  ·  !3 10:00 Reunión', 'alarma'), @('aplazar  ·  aplazar 10', 'que vuelva a sonar'), @('tono 3', 'tono habitual (1-5)'), @('editar 1 Texto nuevo  ·  editar 1 15:30', 'cambiar'), @('borrar 1', 'eliminar')) }
}
if (-not $Text.ContainsKey($Lang)) { $Lang = 'en' }
$T = $Text[$Lang]
$WhenPattern = '(?:(?:today|tomorrow|hoy|ma\u00f1ana|manana|\d{4}-\d{2}-\d{2})\s+)?\d{1,2}:\d{2}|\d{1,4}\s*h(?:\s*\d{1,2}\s*(?:min|m)?)?|\d{1,6}\s*(?:min|m)'

function Read-When([string]$s) {
  $s = $s.Trim().ToLowerInvariant(); $now = Get-Date
  if ($s -match '^(?:(\d{1,4})\s*h)?\s*(?:(\d{1,6})\s*(?:min|m)?)?$' -and ($matches[1] -or $matches[2])) {
    $m = 60 * [int]$matches[1] + [int]$matches[2]
    if ($m -lt 1 -or $m -gt 525600) { throw $T.min }
    return $now.AddMinutes($m)
  }
  if ($s -notmatch '^(?:(\S+)\s+)?(\d{1,2}):(\d{2})$') { throw $T.unclear }
  $day = $matches[1]; $h = [int]$matches[2]; $m = [int]$matches[3]
  if ($h -gt 23 -or $m -gt 59) { throw $T.noTime }
  $d = $now.Date
  if ($day -match '^(tomorrow|ma.ana)$') { $d = $d.AddDays(1) }
  elseif ($day -match '-') {
    $p = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($day, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$p)) { throw $T.noDate }
    $d = $p
  }
  $d = $d.AddHours($h).AddMinutes($m)
  if ($d -le $now) { if ($day) { throw $T.past }; $d = $d.AddDays(1) }
  return $d
}
function Get-Reminders {
  Get-ChildItem $Pending -Filter *.json -ErrorAction SilentlyContinue | ForEach-Object { Get-Content $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } | Sort-Object { [datetime]$_.at }
}
function New-Reminder([string]$when, [string]$what, [bool]$alarm, [int]$tone) {
  $at = Read-When $when; $id = [guid]::NewGuid().ToString('N'); $file = Join-Path $Pending "$id.json"
  New-Item -ItemType Directory -Force $Pending | Out-Null
  @{ id = $id; at = $at.ToString('o'); text = $what; alarm = $alarm; tone = $tone; ringing = $false } | ConvertTo-Json | Set-Content $file -Encoding UTF8
  try {
    # only the generated id reaches the command line, never the text
    $a = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ('"{0}" send {1}' -f (Join-Path $Base 'hidden.vbs'), $id)
    $o = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskPath $TaskPath -TaskName $id -Action $a -Trigger (New-ScheduledTaskTrigger -Once -At $at) -Settings $o | Out-Null
  } catch { Remove-Item $file; throw }
  return $at
}
function Remove-Reminder([string]$id) {
  Unregister-ScheduledTask -TaskPath $TaskPath -TaskName $id -Confirm:$false -ErrorAction SilentlyContinue
  Remove-Item (Join-Path $Pending "$id.json") -ErrorAction SilentlyContinue
}
# Every alarm that is ringing rings again in that many minutes. Returns the new time, or nothing if none was ringing.
function Invoke-Snooze([int]$minutes = 5) {
  if ($minutes -lt 1 -or $minutes -gt 1440) { throw $T.min }
  $at = $null
  foreach ($r in @(Get-Reminders | Where-Object ringing)) {
    $at = New-Reminder "${minutes}m" $r.text $true ([int]$r.tone)
    Remove-Reminder $r.id   # its file is gone: the ringing loop of send.ps1 ends
  }
  return $at
}
function Get-Tone {
  $f = Join-Path $Base 'tone.txt'
  if ((Test-Path $f) -and (Get-Content $f -Raw) -match '[1-5]') { return [int]$matches[0] }
  return 1
}
function Send-Api([string]$path, $body) {
  $b = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 5))
  Invoke-RestMethod "$Api/$path" -Method Post -ContentType 'application/json' -Body $b -TimeoutSec 10 | Out-Null
}
function Get-Settings {
  $r = Invoke-WebRequest "$Api/settings" -UseBasicParsing -TimeoutSec 10
  @{ version = [string]$r.Headers['X-Config-Version']; config = ([Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) | ConvertFrom-Json) }
}
function Save-Settings($s) {
  $b = [Text.Encoding]::UTF8.GetBytes(($s.config | ConvertTo-Json -Depth 100 -Compress))
  Invoke-RestMethod "$Api/settings" -Method Put -ContentType 'application/json' -Headers @{ 'X-Config-Version' = $s.version } -Body $b -TimeoutSec 20 | Out-Null
}
