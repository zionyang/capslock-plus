#requires -Version 7.2
param([Parameter(Mandatory)][string]$Path)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
function Get-EntryHash($entry) {
    $stream = $entry.Open()
    try { (Get-FileHash -InputStream $stream).Hash } finally { $stream.Dispose() }
}

$package = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Path))
try {
    $required = 'Capslock++.exe', 'build-manifest.json', 'LICENSE', 'THIRD-PARTY-NOTICES.md',
        'AutoHotkey-LICENSE.txt', 'Capslock++-source.zip', 'AutoHotkey-2.0.22-source.zip'
    if (Compare-Object $required $package.Entries.FullName -CaseSensitive) { throw 'Incorrect distribution contents' }
    $reader = [IO.StreamReader]::new($package.GetEntry('build-manifest.json').Open())
    try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($manifest.name -cne 'Capslock++' -or $manifest.artifact.file -cne 'Capslock++.exe' -or
        $manifest.programVersion -notmatch '^\d+\.\d+\.\d+$') {
        throw 'Incorrect product name, version or executable in the manifest'
    }
    $expectedName = "Capslock++-v$($manifest.programVersion)-$($manifest.source.commit).zip"
    if ((Split-Path -Leaf $Path) -cne $expectedName) { throw 'Incorrect distribution filename' }
    $commit = git -C $repo rev-parse --verify HEAD
    if ($LASTEXITCODE -ne 0 -or $manifest.source.dirty -or $manifest.source.commit -cne $commit) {
        throw 'Manifest does not identify the expected clean revision'
    }
    if ((Get-EntryHash $package.GetEntry('Capslock++.exe')) -ne $manifest.artifact.sha256) {
        throw 'Packaged executable does not match the manifest'
    }
    $source = [IO.Compression.ZipArchive]::new($package.GetEntry('Capslock++-source.zip').Open())
    try {
        $paths = @(git -c core.quotepath=false -C $repo ls-tree --name-only -r $commit)
        if ($LASTEXITCODE -ne 0 -or (Compare-Object $paths $source.Entries.FullName -CaseSensitive)) {
            throw 'Packaged source file list differs from the source commit'
        }
        foreach ($file in $manifest.userAHK.files) {
            if ((Get-EntryHash $source.GetEntry($file.path)) -ne $file.sha256) {
                throw "Embedded script differs from packaged source: $($file.path)"
            }
        }
        foreach ($name in 'LICENSE', 'THIRD-PARTY-NOTICES.md') {
            if ((Get-EntryHash $package.GetEntry($name)) -ne (Get-FileHash -LiteralPath (Join-Path $repo $name)).Hash) {
                throw "Incorrect packaged notice: $name"
            }
        }
    } finally { $source.Dispose() }
    $runtime = [IO.Compression.ZipArchive]::new($package.GetEntry('AutoHotkey-2.0.22-source.zip').Open())
    try {
        $prefix = 'AutoHotkey-634c49a7e9429ab976166ff5ca5ecaafc44adade'
        foreach ($name in 'AutoHotkeyx.sln', 'source/script.cpp', 'source/lib_pcre/pcre/LICENCE') {
            if (!$runtime.GetEntry("$prefix/$name")) { throw "Missing runtime source: $name" }
        }
        if ((Get-EntryHash $runtime.GetEntry("$prefix/license.txt")) -ne (Get-EntryHash $package.GetEntry('AutoHotkey-LICENSE.txt'))) {
            throw 'Incorrect runtime license'
        }
    } finally { $runtime.Dispose() }
} finally { $package.Dispose() }
'Distribution contents, source revision, embedded scripts, executable and notices verified.'
