' Runs a script of this folder without a console window
Set a = WScript.Arguments
d = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
c = "watch.ps1"""
If a.Count = 1 Then c = "stop.ps1"""
If a.Count = 2 Then c = "send.ps1"" -Id " & a(1)
CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & d & "\" & c, 0, False
