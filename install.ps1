# Installs for the current Windows user. No administrator rights and no downloads.
param([ValidateSet('en', 'es')][string]$Language = 'en')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
$dest = Join-Path $env:LOCALAPPDATA 'PhoneBoxReminders'
try { $null = Invoke-RestMethod http://127.0.0.1:8765/api/push -TimeoutSec 5 } catch { throw 'PhoneBox is not running on 127.0.0.1:8765. Start it and try again.' }
New-Item -ItemType Directory -Force $dest | Out-Null
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match ([regex]::Escape($dest) + '\\watch\.ps1') } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Copy-Item (Join-Path $here 'src\*') $dest -Force
Set-Content (Join-Path $dest 'language.txt') $Language -Encoding ASCII
. (Join-Path $dest 'common.ps1')
Copy-Item (Join-Path $env:APPDATA 'PhoneBox\config.json') (Join-Path $dest 'config-before-install.json') -Force
$s = Get-Settings
$changed = $false
$button = @'
<style>
body{display:flex;gap:6px;align-items:stretch}
button{flex:1;border:0;border-radius:12px;font:600 16px sans-serif;color:#fff;background:rgba(255,255,255,.08)}
button.on{background:#0d9488} #b{background:#dc2626} #z{background:#d97706} [hidden]{display:none!important}
span{align-self:center;font-size:13px;opacity:.75;padding:0 4px}
</style>
<button id="z" hidden>@SNOOZE@</button><button id="b" hidden>@STOP@</button><span class="t">@TONE@</span>
<script>
// each tone: [start, length, frequency, wave]
var TONES = {
  1: [[0, .15, 880, 'sine'], [.25, .15, 880, 'sine'], [.5, .15, 880, 'sine']],
  2: [[0, .3, 784, 'sine'], [.35, .5, 587, 'sine']],
  3: [[0, .4, 600, 'sawtooth'], [.45, .4, 900, 'sawtooth'], [.9, .4, 600, 'sawtooth']],
  4: [[0, .15, 523, 'triangle'], [.18, .15, 659, 'triangle'], [.36, .15, 784, 'triangle'], [.54, .4, 1047, 'triangle']],
  5: [[0, .07, 1500, 'square'], [.12, .07, 1500, 'square'], [.24, .07, 1500, 'square'], [.36, .07, 1500, 'square']]
};
var timer = 0, ctx, tone = 1, tried, seen = Date.now();
function play() {
  try {
    ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
    (TONES[tone] || TONES[1]).forEach(function (n) {
      var o = ctx.createOscillator(), g = ctx.createGain(), at = ctx.currentTime + n[0];
      o.type = n[3]; o.frequency.value = n[2]; g.gain.value = .4; o.connect(g); g.connect(ctx.destination);
      o.start(at); o.stop(at + n[1]);
    });
  } catch (e) {}
}
// data comes only while the page is shown: without it the alarm keeps quiet
function again() { if (Date.now() - seen < 10000) play(); }
phonebox.on('state', function () { seen = Date.now(); });
phonebox.on('push', function (p) {
  var i = p && p['KEY-alarm'], d = i && (i.data || i), on = !!d && d.value === 'ringing';
  seen = Date.now();
  if (d) tone = +d.unit || 1;
  if (d && d.value === 'try' && tried !== d.sub && Date.now() - i.at < 15000) { tried = d.sub; play(); }
  if (on && !timer) { play(); timer = setInterval(again, 2500); }
  if (!on && timer) { clearInterval(timer); timer = 0; }
  b.hidden = !on; z.hidden = !on;
  document.querySelectorAll('.t').forEach(function (e) { e.hidden = on; });
  mark();
});
function mark() { document.querySelectorAll('button.t').forEach(function (e) { e.classList.toggle('on', +e.textContent === tone); }); }
for (var n = 1; n <= 5; n++) (function (n) {
  var k = document.createElement('button');
  k.className = 't'; k.textContent = n;
  k.onclick = function () { tone = n; mark(); play(); phonebox.run('@TONEID@', n); };
  document.body.appendChild(k);
})(n);
b.onclick = function () { phonebox.run('@STOPID@'); };
z.onclick = function () { phonebox.run('@SNOOZEID@'); };
</script>
'@.Replace('@TONEID@', $ToneId).Replace('@STOPID@', $ShortcutId).Replace('@SNOOZEID@', $SnoozeId).Replace('KEY', $PushKey).Replace('@STOP@', $T.stop).Replace('@SNOOZE@', $T.snooze).Replace('@TONE@', $T.toneKey)
if (-not ($s.config.shortcuts | Where-Object id -eq $ShortcutId)) {
  $s.config.shortcuts = @($s.config.shortcuts) + @{ id = $ShortcutId; label = $T.stop; icon = [char]::ConvertFromUtf32(0x1F515); color = '#ef4444'; cmd = (Join-Path $env:SystemRoot 'System32\wscript.exe'); args = ('"{0}" stop' -f (Join-Path $dest 'hidden.vbs')) }
  $changed = $true
}
if (-not ($s.config.shortcuts | Where-Object id -eq $SnoozeId)) {
  $s.config.shortcuts = @($s.config.shortcuts) + @{ id = $SnoozeId; label = $T.snooze; icon = [char]::ConvertFromUtf32(0x1F4A4); color = '#d97706'; cmd = (Join-Path $env:SystemRoot 'System32\wscript.exe'); args = ('"{0}" snooze' -f (Join-Path $dest 'hidden.vbs')) }
  $changed = $true
}
if (-not ($s.config.shortcuts | Where-Object id -eq $ToneId)) {
  $s.config.shortcuts = @($s.config.shortcuts) + @{ id = $ToneId; label = $T.toneKey; icon = [char]::ConvertFromUtf32(0x1F3B5); color = '#0d9488'; cmd = (Join-Path $env:SystemRoot 'System32\wscript.exe'); args = ('"{0}" tone {{value}}' -f (Join-Path $dest 'hidden.vbs')); value = @{ min = 1; max = 5; step = 1 } }
  $changed = $true
}
# an older install: only its button is renewed, the page keeps its layout
$mine = ($s.config.pages | Where-Object id -eq $PageId).widgets | Where-Object id -eq 'stop'
if ($mine -and $mine.options.html -ne $button) { $mine.options.html = $button; $changed = $true }
if (-not ($s.config.pages | Where-Object id -eq $PageId)) {
  $page = @{ id = $PageId; title = $T.title; icon = [char]0x23F0 + ''; enabled = $true; widgets = @(
    @{ id = 'note'; type = 'note'; x = 0; y = 0; w = 5; h = 6; options = @{ text = ''; color = '#fbbf24' } }
    @{ id = 'list'; type = 'push'; x = 5; y = 0; w = 7; h = 3; options = @{ key = $PushKey; title = $T.pending; style = 'list' } }
    @{ id = 'stop'; type = 'html'; x = 5; y = 3; w = 7; h = 1; options = @{ html = $button } }
    @{ id = 'examples'; type = 'push'; x = 5; y = 4; w = 7; h = 2; options = @{ key = "$PushKey-examples"; title = $T.examples; style = 'list' } }) }
  $s.config.pages = @($s.config.pages) + $page
  $changed = $true
}
if ($changed) { Save-Settings $s }
# PhoneBox shows a program's own icon over the emoji, and wscript.exe has one: each shortcut gets a line icon of its own
$icons = @{
  $ShortcutId = 'M10.268 21a2 2 0 0 0 3.464 0|M17 17H4a1 1 0 0 1-.74-1.673C4.59 13.956 6 12.499 6 8a6 6 0 0 1 .258-1.742|m2 2 20 20|M8.668 3.01A6 6 0 0 1 18 8c0 2.687.77 4.653 1.707 6.05'
  $ToneId = 'M9 18V5l12-2v13|M3 18a3 3 0 1 0 6 0a3 3 0 1 0 -6 0|M15 16a3 3 0 1 0 6 0a3 3 0 1 0 -6 0'
  $SnoozeId = 'M4 13a8 8 0 1 0 16 0a8 8 0 1 0 -16 0|M12 9v4l2 2|M5 3 2 6|m22 6-3-3|M6.38 18.7 4 21|M17.64 18.67 20 21'
}
foreach ($id in $icons.Keys) {
  $paths = ($icons[$id] -split '\|' | ForEach-Object { '<path d="{0}"/>' -f $_ }) -join ''
  $svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">' + $paths + '</svg>'
  $v = (Get-Settings).version
  Invoke-RestMethod "$Api/settings/shortcut-icon?id=$id" -Method Post -ContentType 'image/svg+xml' -Headers @{ 'X-Config-Version' = $v } -Body ([Text.Encoding]::UTF8.GetBytes($svg)) -TimeoutSec 10 | Out-Null
}
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'PhoneBox Reminders.lnk'
$k = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$k.TargetPath = Join-Path $env:SystemRoot 'System32\wscript.exe'; $k.Arguments = '"{0}"' -f (Join-Path $dest 'hidden.vbs'); $k.WorkingDirectory = $dest; $k.Save()
Start-Process $lnk
$k = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'PhoneBox Reminders.lnk'))
$k.TargetPath = Join-Path $env:SystemRoot 'System32\wscript.exe'; $k.Arguments = '"{0}" window' -f (Join-Path $dest 'hidden.vbs'); $k.WorkingDirectory = $dest
$k.IconLocation = Join-Path $dest 'reminders.ico'; $k.Save()
'Installed. The Reminders page is the last page of the panel.'
