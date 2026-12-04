# Snoozes every alarm that is ringing for 5 minutes. Run by the panel's button through a PhoneBox shortcut.
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
$at = Invoke-Snooze 5
Send-Api "push/$PushKey-alarm" @{ value = 'quiet'; unit = [string](Get-Tone) }
Send-Api 'notify' @{ title = $T.title; text = $(if ($at) { $T.snoozed -f $at.ToString('HH:mm') } else { $T.quiet }); level = 'ok'; seconds = 4 }
