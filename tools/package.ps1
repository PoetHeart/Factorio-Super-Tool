param([string]$OutputDirectory = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$src = Join-Path (Split-Path -Parent $PSScriptRoot) 'super-item-pack'
$license = Get-Item -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'LICENSE')
$meta = Get-Content -LiteralPath (Join-Path $src 'info.json') -Encoding UTF8 -Raw | ConvertFrom-Json
$top = "$($meta.name)_$($meta.version)"
$out = Join-Path $OutputDirectory "$top.zip"
$tmp = "$out.$([guid]::NewGuid().ToString('N')).tmp"
Add-Type -AssemblyName System.IO.Compression
$stream = [IO.File]::Open($tmp, [IO.FileMode]::CreateNew)
try {
  $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$true)
  try {
    $files = @(Get-ChildItem -LiteralPath $src -File -Recurse | Sort-Object FullName) + $license
    foreach ($file in $files) {
      $rel = if ($file.FullName -eq $license.FullName) { 'LICENSE' } else { $file.FullName.Substring($src.Length + 1).Replace('\','/') }
      $entry = $zip.CreateEntry("$top/$rel", [IO.Compression.CompressionLevel]::Optimal)
      $entry.LastWriteTime = [DateTimeOffset]::new(2026,1,1,0,0,0,[TimeSpan]::Zero)
      $target = $entry.Open()
      try { $inputStream = $file.OpenRead(); try { $inputStream.CopyTo($target) } finally { $inputStream.Dispose() } }
      finally { $target.Dispose() }
    }
  } finally { $zip.Dispose() }
} finally { $stream.Dispose() }
Move-Item -LiteralPath $tmp -Destination $out -Force
Write-Output $out
