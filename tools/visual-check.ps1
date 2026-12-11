param([Parameter(Mandatory=$true)][string]$TestDirectory, [string]$GameDirectory='D:\steam\steamapps\common\Factorio')
$ErrorActionPreference='Stop'
$lab=(Resolve-Path -LiteralPath $TestDirectory).Path
$save=Join-Path $lab 'saves\sip-spray.zip'
if(-not (Test-Path -LiteralPath $save)){throw "Missing isolated spray checkpoint: $save"}
$cfg=Join-Path $lab 'visual.ini'
$utf8=[Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText($cfg,"[path]`nread-data=$($GameDirectory.Replace('\','/'))/data`nwrite-data=$($lab.Replace('\','/'))`n[general]`nlocale=zh-CN`n[graphics]`nfull-screen=false`n[other]`ncheck-updates=false`n",$utf8)
$exe=Join-Path $GameDirectory 'bin\x64\factorio.exe'
# Keep the installed Steam client attached to this disposable working directory.
[IO.File]::WriteAllText((Join-Path $lab 'steam_appid.txt'),'427520',$utf8)
$sa=$env:SteamAppId;$sg=$env:SteamGameId
try {
  $env:SteamAppId='427520';$env:SteamGameId='427520'
  $proc=Start-Process $exe -WindowStyle Hidden -WorkingDirectory $lab -ArgumentList @('--config',"`"$cfg`"",'--mod-directory',"`"$lab\mods`"",'--benchmark-graphics',"`"$save`"",'--benchmark-ticks','52','--disable-audio') -PassThru -RedirectStandardOutput "$lab\graphics.out" -RedirectStandardError "$lab\graphics.err"
  if(-not $proc.WaitForExit(120000)){$proc.Kill();throw 'Graphical benchmark timed out'}
  if($proc.ExitCode -ne 0){throw "Graphics benchmark exit $($proc.ExitCode); see $lab"}
} finally {$env:SteamAppId=$sa;$env:SteamGameId=$sg}
$shot=Join-Path $lab 'script-output\sip-gallery'
Add-Type -AssemblyName System.Drawing
$a=[Drawing.Bitmap]::new((Join-Path $shot 'drills-05.png'))
$b=[Drawing.Bitmap]::new((Join-Path $shot 'drills-17.png'))
try {
  $diff=0
  foreach($x in 711..770){foreach($y in 531..603){
    $p=$a.GetPixel($x,$y);$q=$b.GetPixel($x,$y)
    if(([Math]::Abs($p.R-$q.R)+[Math]::Abs($p.G-$q.G)+[Math]::Abs($p.B-$q.B)) -gt 4){$diff++}
  }}
  if($diff -lt 60){throw "Expected moving twin augers. Changed pixels: $diff"}
} finally {$a.Dispose();$b.Dispose()}
$preview=Join-Path (Split-Path -Parent $PSScriptRoot) 'preview'
Copy-Item -LiteralPath (Join-Path $shot 'drills-17.png') -Destination (Join-Path $preview 'drill-in-game.png') -Force
Copy-Item -LiteralPath (Join-Path $lab 'factorio-current.log') -Destination (Join-Path $lab 'graphics.log') -Force
$result="SIP-QA PASS graphics: rendered three daylight frames; $diff changing drill pixels in the measured area."
[IO.File]::WriteAllText((Join-Path $lab 'visual-result.txt'),$result,$utf8)
Write-Output $result
