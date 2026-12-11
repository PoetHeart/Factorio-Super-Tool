param([Parameter(Mandatory=$true)][string]$TestDirectory,[string]$GameDirectory='D:\steam\steamapps\common\Factorio')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$lab=(Resolve-Path -LiteralPath $TestDirectory).Path
$sim=Join-Path $lab 'two-player-simulation'
$mods=Join-Path $sim 'mods'
$fixture=Join-Path $mods 'sip-exchange-test'
[void][IO.Directory]::CreateDirectory($fixture)
$release=Get-Item -LiteralPath (Join-Path $lab 'mods\super-item-pack_1.2.0.zip')
Copy-Item -LiteralPath $release.FullName -Destination $mods -Force
Copy-Item -LiteralPath (Join-Path $root 'tests\armor-multiplayer.lua') -Destination (Join-Path $fixture 'control.lua') -Force
$utf=[Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText((Join-Path $fixture 'info.json'),'{"name":"sip-exchange-test","version":"1.0.0","title":"Armor exchange test","author":"Local QA","factorio_version":"2.1","dependencies":["super-item-pack"]}',$utf)
# The simulation API supplies two independent, connected LuaPlayers to the actual mod.
$simulation=@'
data.raw["utility-constants"].default.main_menu_simulations = {armor_exchange = {
  length = 3600, checkboard = true, init_update_count = 95, mods = {"super-item-pack", "sip-exchange-test"},
  init = [[local amber = game.simulation.create_test_player{name = "Amber"}
           local jade = game.simulation.create_test_player{name = "Jade"}
           assert(amber.index ~= jade.index and #game.connected_players == 2)
           game.tick_paused = false]]
}}
'@
[IO.File]::WriteAllText((Join-Path $fixture 'data-final-fixes.lua'),$simulation,$utf)
[IO.File]::WriteAllText((Join-Path $mods 'mod-list.json'),'{"mods":[{"name":"base","enabled":true},{"name":"super-item-pack","enabled":true},{"name":"sip-exchange-test","enabled":true}]}',$utf)
$cfg=Join-Path $sim 'config.ini'
[IO.File]::WriteAllText($cfg,"[path]`nread-data=$($GameDirectory.Replace('\','/'))/data`nwrite-data=$($sim.Replace('\','/'))`n[graphics]`nfull-screen=false`n[other]`ncheck-updates=false`n",$utf)
[IO.File]::WriteAllText((Join-Path $sim 'steam_appid.txt'),'427520',$utf)
$oldApp=$env:SteamAppId;$oldGame=$env:SteamGameId
try {
  $env:SteamAppId='427520';$env:SteamGameId='427520'
  $out=Join-Path $sim 'client.out'
  $exe=Join-Path $GameDirectory 'bin\x64\factorio.exe'
  $proc=Start-Process $exe -WindowStyle Hidden -PassThru -WorkingDirectory $sim -RedirectStandardOutput $out -RedirectStandardError (Join-Path $sim 'client.err') -ArgumentList @('--config',('"{0}"' -f $cfg),'--mod-directory',('"{0}"' -f $mods),'--disable-audio','--window-size','640x480','--graphics-quality','medium')
  $end=[DateTime]::UtcNow.AddSeconds(55)
  try {
    do {
      Start-Sleep -Milliseconds 250
      $passed=Select-String -LiteralPath $out -Pattern 'SIP-QA PASS two game players'
      if($passed){$passed.Line;return}
      if(Select-String -LiteralPath $out -Pattern 'SIP-QA FAIL exchange|non-recoverable error|Error while running event|Error Util.cpp' -Quiet){break}
    } while(-not $proc.HasExited -and [DateTime]::UtcNow -lt $end)
    Get-Content $out -Tail 15 | Out-Host
    throw "Two-player armor exchange failed. See $out"
  } finally {if(-not $proc.HasExited){$proc.Kill();$proc.WaitForExit()};$proc.Dispose()}
} finally {$env:SteamAppId=$oldApp;$env:SteamGameId=$oldGame}
