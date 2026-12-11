param([Parameter(Mandatory=$true)][string]$TestDirectory,[string]$GameDirectory='D:\steam\steamapps\common\Factorio')
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$lab=(Resolve-Path -LiteralPath $TestDirectory).Path
$ui=Join-Path $lab 'orbit-client'
$scenario=Join-Path $ui 'scenarios\sip-orbit-gallery'
[void][IO.Directory]::CreateDirectory($scenario)
Copy-Item -LiteralPath (Join-Path $root 'tests\orbit-gallery.lua') -Destination (Join-Path $scenario 'control.lua') -Force
$utf=[Text.UTF8Encoding]::new($false)
$cfg=Join-Path $ui 'config.ini'
[IO.File]::WriteAllText($cfg,"[path]`nread-data=$($GameDirectory.Replace('\','/'))/data`nwrite-data=$($ui.Replace('\','/'))`n[general]`nlocale=zh-CN`nenable-blueprint-storage-cloud-sync=false`n[graphics]`nfull-screen=false`n[controls]`nsip-open-hold=F9`n[other]`ncheck-updates=false`n",$utf)
[IO.File]::WriteAllText((Join-Path $ui 'steam_appid.txt'),'427520',$utf)
if(-not ('SipOrbitTestWindow' -as [type])){
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class SipOrbitTestWindow {
  delegate bool Callback(IntPtr hwnd, IntPtr arg);
  [DllImport("user32.dll")] static extern bool EnumWindows(Callback callback, IntPtr arg);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr hwnd, StringBuilder buf, int size);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr key, IntPtr flags);
  public static IntPtr Find(uint pid) {
    IntPtr found=IntPtr.Zero;
    EnumWindows((h,a)=>{uint id; GetWindowThreadProcessId(h,out id); var cls=new StringBuilder(128);
      GetClassName(h,cls,128); string name=cls.ToString().ToLowerInvariant();
      if(id==pid && (name.Contains("sdl")||name.Contains("allegro")||name.Contains("factorio"))) found=h;
      return true;}, IntPtr.Zero);
    return found;
  }
  public static void Key(IntPtr hwnd, int key, int scan, bool down) {
    int flags=(scan<<16)|1;
    if(!down) flags |= unchecked((int)0xC0000000);
    if(!PostMessage(hwnd,down?0x100u:0x101u,new IntPtr(key),new IntPtr(flags))) throw new Exception("Failed to post test key");
  }
}
"@
}
function Wait-ForOutput([string]$pattern,[int]$seconds){
  $end=[DateTime]::UtcNow.AddSeconds($seconds)
  do {
    if(Select-String -LiteralPath $stdout -SimpleMatch -Pattern $pattern -Quiet){return}
    if($process.HasExited -or (Select-String -LiteralPath $stdout -Pattern 'Error while running event|non-recoverable error|Error Util.cpp' -Quiet)){break}
    Start-Sleep -Milliseconds 80
  }while([DateTime]::UtcNow -lt $end)
  Get-Content $stdout -Tail 14 | Out-Host
  throw "Missing $pattern in $stdout"
}
$previousApp=$env:SteamAppId;$previousGame=$env:SteamGameId
$mods=Join-Path $lab 'mods';$exe=Join-Path $GameDirectory 'bin\x64\factorio.exe'
$stdout=Join-Path $ui 'client.out'
try {
  $env:SteamAppId='427520';$env:SteamGameId='427520'
  $process=Start-Process $exe -WindowStyle Hidden -PassThru -WorkingDirectory $ui -RedirectStandardOutput $stdout -RedirectStandardError (Join-Path $ui 'client.err') -ArgumentList @('--config',('"{0}"' -f $cfg),'--mod-directory',('"{0}"' -f $mods),'--load-scenario','sip-orbit-gallery','--disable-audio','--window-size','960x600')
  try {
    Wait-ForOutput 'SIP-QA WINDOW READY' 55
    $hwnd=[SipOrbitTestWindow]::Find([uint32]$process.Id)
    if($hwnd -eq [IntPtr]::Zero){$process.Refresh();$hwnd=$process.MainWindowHandle}
    if($hwnd -eq [IntPtr]::Zero){throw 'No isolated test client window'}
    Start-Sleep -Milliseconds 450
    [SipOrbitTestWindow]::Key($hwnd,120,67,$true);[SipOrbitTestWindow]::Key($hwnd,120,67,$false)
    Wait-ForOutput 'SIP-QA ARMOR WINDOW OPEN' 6
    [SipOrbitTestWindow]::Key($hwnd,27,1,$true);[SipOrbitTestWindow]::Key($hwnd,27,1,$false)
    Wait-ForOutput 'SIP-QA ARMOR WINDOW CLOSED' 6
    [SipOrbitTestWindow]::Key($hwnd,32,57,$true)
    Wait-ForOutput 'SIP-QA PHYSICAL SPACE RELEASE REQUEST' 30
    [SipOrbitTestWindow]::Key($hwnd,32,57,$false)
    Wait-ForOutput 'SIP-QA PASS physical key' 15
    Wait-ForOutput 'Saving finished' 10
  }finally{if(-not $process.HasExited){$process.Kill();$process.WaitForExit()};$process.Dispose()}
} finally {$env:SteamAppId=$previousApp;$env:SteamGameId=$previousGame}
$checkpoint=Join-Path $ui 'saves\_autosave-sip-armor-orbit.zip'
Copy-Item -LiteralPath $checkpoint -Destination (Join-Path $lab 'saves\sip-armor-orbit.zip') -Force
$frames=Join-Path $ui 'script-output\sip-orbit'
$art=Join-Path $root 'preview'
Copy-Item -LiteralPath (Join-Path $frames 'combat.png') -Destination (Join-Path $art 'orbit-in-game.png') -Force
& node (Join-Path $PSScriptRoot 'make-orbit-preview.mjs') $frames (Join-Path $art 'orbit-lasers.png')
if($LASTEXITCODE -ne 0){throw 'Failed to encode the game preview'}
Select-String -LiteralPath $stdout -Pattern 'SIP-QA' | ForEach-Object {$_.Line}
