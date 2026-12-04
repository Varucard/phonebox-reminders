' Runs a script of this folder without a console window
Set a = WScript.Arguments
d = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
c = "watch.ps1"""
If a.Count = 1 Then
  If a(0) = "window" Then
    c = "window.ps1"""
  ElseIf a(0) = "snooze" Then
    c = "snooze.ps1"""
  Else
    c = "stop.ps1"""
  End If
End If
If a.Count = 2 Then
  If a(0) = "tone" Then c = "tone.ps1"" -Tone " & a(1) Else c = "send.ps1"" -Id " & a(1)
End If
CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & d & "\" & c, 0, False
