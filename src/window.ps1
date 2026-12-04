# The same reminders, from the computer.
. (Join-Path (Split-Path -Parent $PSCommandPath) 'common.ps1')
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace PB -Name Win -MemberDefinition '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);'
[Windows.Forms.Application]::EnableVisualStyles()
$L = @{
  en = @{ what = 'What'; when = 'When'; alarm = 'Alarm (repeats until stopped)'; tone = 'Tone'; usual = 'Usual'; add = 'Add'; save = 'Save change'; edit = 'Edit'; del = 'Delete'; stop = 'Stop the alarm'; snooze = 'Snooze 5 min'; tip = 'Examples: 25m, 1h30m, 10:00, tomorrow 9:00'; keep = 'Empty "When" keeps the time'; need = 'Write what to remember.'; ok = 'Done: {0}'; gone = 'It was already sent.' }
  es = @{ what = 'Qué'; when = 'Cuándo'; alarm = 'Alarma (se repite hasta apagarla)'; tone = 'Tono'; usual = 'Habitual'; add = 'Agregar'; save = 'Guardar cambio'; edit = 'Editar'; del = 'Borrar'; stop = 'Apagar la alarma'; snooze = 'Aplazar 5 min'; tip = 'Ejemplos: 25m, 1h30m, 10:00, mañana 9:00'; keep = 'Si dejás «Cuándo» vacío, no cambia la hora'; need = 'Escribí qué recordar.'; ok = 'Listo: {0}'; gone = 'Ese ya salió.' }
}[$Lang]
$v = New-Object Windows.Forms.Form -Property @{ Text = $T.title; ClientSize = '460,420'; StartPosition = 'CenterScreen'; FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; Font = (New-Object Drawing.Font 'Segoe UI', 10) }
$v.Icon = New-Object Drawing.Icon (Join-Path $Base 'reminders.ico')
function Put($type, $p) { $c = New-Object "Windows.Forms.$type" -Property $p; $v.Controls.Add($c); $c }
$null = Put Label @{ Text = $L.what; Location = '12,15'; Size = '70,24' }
$what = Put TextBox @{ Location = '85,12'; Size = '363,26' }
$null = Put Label @{ Text = $L.when; Location = '12,50'; Size = '70,24' }
$when = Put TextBox @{ Location = '85,47'; Size = '200,26' }
$add = Put Button @{ Text = $L.add; Location = '300,45'; Size = '148,30' }
$alarm = Put CheckBox @{ Text = $L.alarm; Location = '85,82'; Size = '240,26' }
$null = Put Label @{ Text = $L.tone; Location = '328,85'; Size = '42,24' }
$tone = Put ComboBox @{ Location = '372,82'; Size = '76,26'; DropDownStyle = 'DropDownList'; Enabled = $false }
[void]$tone.Items.AddRange(@($L.usual, '1', '2', '3', '4', '5')); $tone.SelectedIndex = 0
$msg = Put Label @{ Text = $L.tip; Location = '12,116'; Size = '436,24' }
$list = Put ListBox @{ Location = '12,144'; Size = '436,226'; IntegralHeight = $false }
$edit = Put Button @{ Text = $L.edit; Location = '12,380'; Size = '100,30' }
$del = Put Button @{ Text = $L.del; Location = '120,380'; Size = '100,30' }
$snooze = Put Button @{ Text = $L.snooze; Location = '232,380'; Size = '108,30' }
$stop = Put Button @{ Text = $L.stop; Location = '348,380'; Size = '100,30' }
$script:ids = @(); $script:editing = $null; $script:shown = $null
function Refresh-List {
  $all = @(Get-Reminders)
  $rows = @($all | ForEach-Object { '{0}   {1}{2}' -f ([datetime]$_.at).ToString($T.date), $(if ($_.alarm) { [char]0x23F0 + ' ' }), $_.text })
  $stop.Enabled = [bool]@($all | Where-Object ringing).Count; $snooze.Enabled = $stop.Enabled
  $key = ($rows -join "`n") + ($all.id -join ',')
  if ($key -eq $script:shown) { return }
  $script:shown = $key
  $chosen = if ($list.SelectedIndex -ge 0) { $script:ids[$list.SelectedIndex] }
  $list.Items.Clear(); $script:ids = @($all | ForEach-Object id)
  foreach ($r in $rows) { [void]$list.Items.Add($r) }
  if ($chosen) { $list.SelectedIndex = [array]::IndexOf($script:ids, $chosen) }
}
function Clear-Form { $script:editing = $null; $what.Clear(); $when.Clear(); $alarm.Checked = $false; $tone.SelectedIndex = 0; $add.Text = $L.add; [void]$what.Focus() }
$alarm.Add_CheckedChanged({ $tone.Enabled = $alarm.Checked })
$add.Add_Click({
  try {
    $text = $what.Text.Trim(); if (-not $text) { throw $L.need }
    if ($script:editing) {
      $file = Join-Path $Pending "$($script:editing).json"
      if (-not (Test-Path $file)) { Clear-Form; throw $L.gone }
      if ($when.Text.Trim()) { $null = New-Reminder $when.Text $text $alarm.Checked $tone.SelectedIndex; Remove-Reminder $script:editing }
      else { $o = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json; $o.text = $text; $o.alarm = $alarm.Checked; $o.tone = $tone.SelectedIndex; $o | ConvertTo-Json | Set-Content $file -Encoding UTF8 }
    } else { $null = New-Reminder $when.Text $text $alarm.Checked $tone.SelectedIndex }
    $msg.Text = $L.ok -f $text
    Clear-Form; Refresh-List
  } catch { $msg.Text = $_.Exception.Message }
})
$edit.Add_Click({
  if ($list.SelectedIndex -lt 0) { return }
  $r = Get-Reminders | Where-Object id -eq $script:ids[$list.SelectedIndex]
  if (-not $r) { $msg.Text = $L.gone; return }
  $script:editing = $r.id; $what.Text = $r.text; $when.Clear(); $alarm.Checked = [bool]$r.alarm; $tone.SelectedIndex = [int]$r.tone
  $add.Text = $L.save; $msg.Text = $L.keep; [void]$what.Focus()
})
$list.Add_DoubleClick({ $edit.PerformClick() })
$del.Add_Click({ if ($list.SelectedIndex -ge 0) { $id = $script:ids[$list.SelectedIndex]; Remove-Reminder $id; if ($script:editing -eq $id) { Clear-Form }; Refresh-List } })
$stop.Add_Click({ Get-Reminders | Where-Object ringing | ForEach-Object { Remove-Reminder $_.id }; Refresh-List })
$snooze.Add_Click({ try { $at = Invoke-Snooze 5; if ($at) { $msg.Text = $T.snoozed -f $at.ToString('HH:mm') } } catch { $msg.Text = $_.Exception.Message }; Refresh-List })
$timer = New-Object Windows.Forms.Timer -Property @{ Interval = 3000 }
$timer.Add_Tick({ try { Refresh-List } catch {} }); $timer.Start()
$v.AcceptButton = $add
# the hidden console's "hide" also applies to the first window, so it is shown again
$v.Add_Shown({ [void][PB.Win]::ShowWindow($v.Handle, 5); $v.Activate(); [void]$what.Focus() })
Refresh-List
[void]$v.ShowDialog()
