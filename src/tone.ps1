# Saves the usual alarm tone. Run by the panel's tone buttons through a PhoneBox shortcut.
param([ValidateRange(1, 5)][int]$Tone)
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
Set-Content (Join-Path $Base 'tone.txt') $Tone -Encoding ASCII
if (-not @(Get-Reminders | Where-Object ringing).Count) { Send-Api "push/$PushKey-alarm" @{ value = 'quiet'; unit = [string]$Tone } }
