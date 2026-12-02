# Stops every alarm that is ringing. Run by the panel's button through a PhoneBox shortcut.
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
$n = 0
foreach ($r in @(Get-Reminders | Where-Object ringing)) { Remove-Reminder $r.id; $n++ }
Send-Api "push/$PushKey-alarm" @{ value = 'quiet' }
Send-Api 'notify' @{ title = $T.title; text = $(if ($n) { $T.stopped } else { $T.quiet }); level = 'ok'; seconds = 4 }
