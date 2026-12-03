#requires -Version 7.2
# Called by build-release.ps1 while the exact compiler input tree still exists.
param(
    [Parameter(Mandatory)][string]$SourceDirectory,
    [Parameter(Mandatory)][string]$BuildTemp,
    [Parameter(Mandatory)][string]$ArtifactPath,
    [Parameter(Mandatory)][string]$ManifestPath,
    [Parameter(Mandatory)][string]$RuntimeSourceArchive
)

$ErrorActionPreference = 'Stop'
$manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
$runtimeCommit = '634c49a7e9429ab976166ff5ca5ecaafc44adade'
$runtimeArchiveHash = 'F0FB1565761C9A0F7202143FAC5AB3CEADCE78E237109F8A4FB08134B4E99A4A'
$baseHashes = @{
    x64 = '511C43998ACC5F40533B18AB010212BEE17C1C9E66D3AA432A8ADE8ED57FD170'
    x86 = 'D141404A3DA348BE83CE3ABC840969269EE37CECF397D3109EA19BAA39D9907A'
}
if ($manifest.runtime.version -ne '2.0.22' -or $manifest.runtime.baseSha256 -ne $baseHashes[$manifest.runtime.architecture]) {
    throw 'The source package supports the official AutoHotkey 2.0.22 x86 and x64 bases.'
}

$package = Join-Path $BuildTemp 'package'
[void][IO.Directory]::CreateDirectory($package)
$runtimeZip = Join-Path $package 'AutoHotkey-2.0.22-source.zip'
Copy-Item -LiteralPath $RuntimeSourceArchive -Destination $runtimeZip
if ((Get-FileHash -LiteralPath $runtimeZip).Hash -ne $runtimeArchiveHash) {
    throw 'AutoHotkey source archive SHA-256 mismatch.'
}
$runtime = [IO.Compression.ZipFile]::OpenRead($runtimeZip)
try {
    $notice = $runtime.GetEntry("AutoHotkey-$runtimeCommit/license.txt")
    [IO.Compression.ZipFileExtensions]::ExtractToFile($notice, (Join-Path $package 'AutoHotkey-LICENSE.txt'))
} finally {
    $runtime.Dispose()
}

Copy-Item -LiteralPath $ArtifactPath, $ManifestPath -Destination $package
foreach ($noticeFile in 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
    Copy-Item -LiteralPath (Join-Path $SourceDirectory $noticeFile) -Destination $package
}
[IO.Compression.ZipFile]::CreateFromDirectory($SourceDirectory, (Join-Path $package 'Capslock++-source.zip'))
$name = "Capslock++-v$($manifest.programVersion)-$($manifest.source.commit).zip"
$destination = Join-Path (Split-Path -Parent $ManifestPath) $name
$temporary = Join-Path (Split-Path -Parent $ManifestPath) ([guid]::NewGuid().ToString('N') + '.tmp')
try {
    [IO.Compression.ZipFile]::CreateFromDirectory($package, $temporary)
    [IO.File]::Move($temporary, $destination, $true)
} finally {
    [IO.File]::Delete($temporary)
}
"Distribution: $destination"
