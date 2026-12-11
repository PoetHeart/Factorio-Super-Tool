param([string]$GameDirectory = 'D:\steam\steamapps\common\Factorio', [switch]$ExpansionOnly, [switch]$Graphics, [switch]$Multiplayer)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$package = & (Join-Path $PSScriptRoot 'package.ps1')
$lab = Join-Path ([IO.Path]::GetTempPath()) ('factorio-sip-' + [guid]::NewGuid().ToString('N'))
$mods = Join-Path $lab 'mods'
$scenario = Join-Path $lab 'scenarios\sip-verification'
foreach ($dir in @($mods,$scenario,(Join-Path $lab 'saves'))) { [void][IO.Directory]::CreateDirectory($dir) }
Copy-Item -LiteralPath $package -Destination $mods
Copy-Item -LiteralPath (Join-Path $root 'tests\control.lua') -Destination $scenario
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText((Join-Path $mods 'mod-list.json'), '{"mods":[{"name":"base","enabled":true},{"name":"super-item-pack","enabled":true}]}', $utf8)
$cfg = Join-Path $lab 'config.ini'
[IO.File]::WriteAllText($cfg, "[path]`nread-data=$($GameDirectory.Replace('\','/'))/data`nwrite-data=$($lab.Replace('\','/'))`n[other]`ncheck-updates=false`n", $utf8)
$exe = Join-Path $GameDirectory 'bin\x64\factorio.exe'
function Test-Factorio($name, $opts, $marker) {
  $stdout = Join-Path $lab "$name.out"
  $stderr = Join-Path $lab "$name.err"
  $argsList = @('--config',"`"$cfg`"",'--mod-directory',"`"$mods`"") + $opts
  $proc = Start-Process -FilePath $exe -ArgumentList $argsList -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  if (-not $proc.WaitForExit(150000)) { $proc.Kill(); throw "Timed out. See $lab" }
  $proc.WaitForExit()
  $log = Join-Path $lab 'factorio-current.log'
  if (Test-Path -LiteralPath $log) { Copy-Item -LiteralPath $log -Destination (Join-Path $lab "$name.log") }
  $lines = @()
  foreach ($f in @($log,$stdout,$stderr)) { if (Test-Path -LiteralPath $f) { $lines += Get-Content -LiteralPath $f -Encoding UTF8 } }
  if ($proc.ExitCode -ne 0 -or -not ($lines -match $marker)) {
    $lines | Select-Object -Unique | Select-Object -Last 36 | Out-Host
    throw "Failed $name, exit $($proc.ExitCode). Logs: $lab"
  }
  $lines | Where-Object {$_ -match 'SIP-QA'} | Select-Object -Unique | Out-Host
}
Write-Host "Isolated Factorio test directory: $lab"
$expanded = Join-Path $lab 'scenarios\sip-expansion'
[void][IO.Directory]::CreateDirectory($expanded)
Copy-Item -LiteralPath (Join-Path $root 'tests\expansion.lua') -Destination (Join-Path $expanded 'control.lua')
Test-Factorio 'expanded' @('--test-scenario','sip-expansion','--test-ticks','2000','--test-arg','expanded') 'SIP-QA PASS expansion'
$field = Join-Path $lab 'scenarios\sip-field'
[void][IO.Directory]::CreateDirectory($field)
Copy-Item -LiteralPath (Join-Path $root 'tests\field-kit.lua') -Destination (Join-Path $field 'control.lua')
Test-Factorio 'field' @('--test-scenario','sip-field','--test-ticks','1000','--test-arg','field') 'SIP-QA PASS field equipment'
if ($ExpansionOnly) {return}
Test-Factorio 'fresh' @('--test-scenario','sip-verification','--test-ticks','1600','--test-arg','fresh') 'SIP-QA PASS fresh'
$transit = Join-Path $lab 'scenarios\sip-transit-test'
[void][IO.Directory]::CreateDirectory($transit)
Copy-Item -LiteralPath (Join-Path $root 'tests\transit.lua') -Destination (Join-Path $transit 'control.lua')
$gallery = Join-Path $lab 'scenarios\sip-drill-gallery'
[void][IO.Directory]::CreateDirectory($gallery)
Copy-Item -LiteralPath (Join-Path $root 'tests\drill-transit.lua') -Destination (Join-Path $gallery 'control.lua')
$legacy=Join-Path $lab 'legacy-mods'
[void][IO.Directory]::CreateDirectory($legacy)
Copy-Item -LiteralPath (Join-Path $root 'super-item-pack_1.0.0.zip') -Destination $legacy
Copy-Item -LiteralPath (Join-Path $mods 'mod-list.json') -Destination $legacy
$settings = Join-Path $lab 'local-server.json'
$config = Get-Content -LiteralPath (Join-Path $GameDirectory 'data\server-settings.example.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$config.name = 'Local mod verification'
$config.visibility.public = $false
$config.visibility.lan = $false
$config.auto_pause = $false
$config.require_user_verification = $false
[IO.File]::WriteAllText($settings,($config | ConvertTo-Json -Depth 8),$utf8)
# Test mode has no autosave loop. Use a private local server for the checkpoint only.
function Save-Fixture($scenarioName,$modDir,$slot) {
$psi = [Diagnostics.ProcessStartInfo]::new()
$psi.FileName = $exe
$psi.Arguments = "--config `"$cfg`" --mod-directory `"$modDir`" --start-server-load-scenario $scenarioName --bind 127.0.0.1:0 --server-settings `"$settings`" --until-tick 65"
$psi.UseShellExecute = $false
$psi.CreateNoWindow = $true
$psi.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
$psi.RedirectStandardInput = $true
$srv = [Diagnostics.Process]::Start($psi)
$savePath = Join-Path $lab "saves\$slot.zip"
try {
  $deadline = [DateTime]::UtcNow.AddSeconds(30)
  while (-not (Test-Path -LiteralPath $savePath) -and -not $srv.HasExited -and [DateTime]::UtcNow -lt $deadline) {
    Start-Sleep -Milliseconds 100
  }
  if (-not $srv.WaitForExit(500)) {
    try { $srv.StandardInput.WriteLine('/quit'); $srv.StandardInput.Flush() } catch [System.IO.IOException] {}
    if (-not $srv.WaitForExit(600)) { $srv.Kill(); $srv.WaitForExit() }
  }
} finally { if (-not $srv.HasExited) { $srv.Kill(); $srv.WaitForExit() }; $srv.Dispose() }
Copy-Item -LiteralPath (Join-Path $lab 'factorio-current.log') -Destination (Join-Path $lab "$slot-checkpoint.log")
$save = Get-Item -LiteralPath $savePath -ErrorAction SilentlyContinue
if (-not $save) { throw "No in-flight save was produced in $lab" }
}
Save-Fixture 'sip-transit-test' $legacy 'sip-transit'
Test-Factorio 'reload' @('--test-save',"`"$lab\saves\sip-transit.zip`"",'--test-ticks','1600','--test-arg','reload') 'SIP-QA PASS reload'
Save-Fixture 'sip-drill-gallery' $mods 'sip-spray'
Test-Factorio 'drill-reload' @('--test-save',"`"$lab\saves\sip-spray.zip`"",'--test-ticks','1600','--test-arg','drill-reload') 'SIP-QA PASS drill reload'
$v11=Join-Path $lab 'version-1.1-mods'
$upgrade=Join-Path $lab 'scenarios\sip-v11-upgrade'
foreach($dir in @($v11,$upgrade)){[void][IO.Directory]::CreateDirectory($dir)}
Copy-Item -LiteralPath (Join-Path $root 'super-item-pack_1.1.0.zip') -Destination $v11
Copy-Item -LiteralPath (Join-Path $mods 'mod-list.json') -Destination $v11
Copy-Item -LiteralPath (Join-Path $root 'tests\upgrade-field.lua') -Destination (Join-Path $upgrade 'control.lua')
Save-Fixture 'sip-v11-upgrade' $v11 'sip-v11-upgrade'
Test-Factorio 'upgrade-field' @('--test-save',"`"$lab\saves\sip-v11-upgrade.zip`"",'--test-ticks','500','--test-arg','upgrade-field') 'SIP-QA PASS upgraded original 1.1.0'
if($Multiplayer){
  & (Join-Path $PSScriptRoot 'multiplayer-check.ps1') -TestDirectory $lab -GameDirectory $GameDirectory
}
if($Graphics){
  & (Join-Path $PSScriptRoot 'visual-check.ps1') -TestDirectory $lab -GameDirectory $GameDirectory
  & (Join-Path $PSScriptRoot 'orbit-visual-check.ps1') -TestDirectory $lab -GameDirectory $GameDirectory
  Test-Factorio 'armor-reload' @('--test-save',"`"$lab\saves\sip-armor-orbit.zip`"",'--test-arg','armor-reload','--test-ticks','100') 'SIP-QA PASS armor hold save reopened'
}
Write-Host "Verified $package"
