#requires -Version 7.2

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Compiler,

    [Parameter(Mandatory)]
    [string]$Base,

    [string]$OutputDirectory = (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist'),

    [string]$Name = 'Capslock++',

    [string]$InterpreterVersion = '2.0.22',

    [string]$CompilerVersion = '1.1.37.02a2',

    [string]$RuntimeSourceArchive,

    [switch]$AllowDirty
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).Path
$compilerPath = (Resolve-Path -LiteralPath $Compiler).Path
$basePath = (Resolve-Path -LiteralPath $Base).Path

$status = & git -C $repoRoot status --porcelain --untracked-files=all
if ($LASTEXITCODE -ne 0) {
    throw 'Unable to inspect the Git worktree'
}
$sourceDirty = -not [string]::IsNullOrWhiteSpace(($status -join "`n"))
if ($sourceDirty -and (!$AllowDirty -or $RuntimeSourceArchive)) {
    throw 'Release builds require a clean worktree; commit or remove unrelated changes first'
}
$sourceCommit = & git -C $repoRoot rev-parse --verify HEAD
if ($LASTEXITCODE -ne 0) { throw 'Unable to identify the source commit' }

$outputPath = [IO.Path]::GetFullPath($OutputDirectory)
[IO.Directory]::CreateDirectory($outputPath) | Out-Null
$artifactPath = Join-Path $outputPath "$Name.exe"
if (Test-Path -LiteralPath $artifactPath) {
    Remove-Item -LiteralPath $artifactPath -Force
}

$userAhkFiles = & git -c core.quotepath=false -C $repoRoot ls-files -- userAHK
if ($LASTEXITCODE -ne 0) {
    throw 'Unable to list embedded userAHK files'
}
$inputFlags = if ($RuntimeSourceArchive) { '--cached' } else { '--cached', '--others', '--exclude-standard' }
$sourceFiles = @(& git -c core.quotepath=false -C $repoRoot ls-files @inputFlags -- . ':(exclude)userAHK')
if ($LASTEXITCODE -ne 0) {
    throw 'Unable to list build inputs'
}
# A public package contains only tracked user scripts. Private builds can
# also embed ignored personal includes, as before.
$userDir = Join-Path $repoRoot 'userAHK'
if ($RuntimeSourceArchive) {
    $sourceFiles += $userAhkFiles
} elseif (Test-Path -LiteralPath $userDir) {
    $sourceFiles += @(Get-ChildItem -LiteralPath $userDir -File -Recurse -Force | ForEach-Object {
        [IO.Path]::GetRelativePath($repoRoot, $_.FullName).Replace('\', '/')
    })
}
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$buildTemp = Join-Path $tempRoot ('CapsLockPlus-Eol-' + [guid]::NewGuid().ToString('N'))
$stagePath = Join-Path $buildTemp 'source'
[IO.Directory]::CreateDirectory($stagePath) | Out-Null
try {
    foreach ($relativePath in $sourceFiles) {
        $from = Join-Path $repoRoot $relativePath
        if (!(Test-Path -LiteralPath $from -PathType Leaf)) { continue }
        $to = Join-Path $stagePath $relativePath
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to)) | Out-Null
        if ($relativePath -notlike 'userAHK/*.ahk') {
            [IO.File]::Copy($from, $to)
            continue
        }
        # Detect BOM-marked encodings. Latin1 round-trips arbitrary BOM-less bytes.
        $reader = [IO.StreamReader]::new($from, [Text.Encoding]::Latin1, $true)
        try {
            $content = $reader.ReadToEnd() -replace '(?<!\r)\n', "`r`n"
            [IO.File]::WriteAllText($to, $content, $reader.CurrentEncoding)
        } finally {
            $reader.Dispose()
        }
    }

    $userAhk = foreach ($relativePath in $userAhkFiles) {
        [ordered]@{
            path = $relativePath
            sha256 = (Get-FileHash -LiteralPath (Join-Path $stagePath $relativePath) -Algorithm SHA256).Hash
        }
    }
    $entryPath = Join-Path $stagePath 'Capslock++.ahk'
    $iconPath = Join-Path $stagePath 'capslock+icon.ico'
    $argumentLine = (
        '/in "{0}" /out "{1}" /base "{2}" /icon "{3}" /compress 0 /silent verbose' -f
        $entryPath, $artifactPath, $basePath, $iconPath
    )
    $compilerProcess = Start-Process -FilePath $compilerPath -ArgumentList $argumentLine `
        -WorkingDirectory $stagePath -PassThru -WindowStyle Hidden
    if (!$compilerProcess.WaitForExit(120000)) {
        $compilerProcess.Kill()
        throw 'Ahk2Exe timed out after 120 seconds'
    }
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    while (!(Test-Path -LiteralPath $artifactPath -PathType Leaf) -and [DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Milliseconds 100
    }
    if ($compilerProcess.ExitCode -ne 0 -or !(Test-Path -LiteralPath $artifactPath -PathType Leaf)) {
        throw "Ahk2Exe failed ($($compilerProcess.ExitCode)) without producing $artifactPath"
    }
    & (Join-Path $PSScriptRoot 'clear-version-padding.ps1') -Path $artifactPath
    $userAhkManifest = @($userAhk | Sort-Object path)
    $userAhkFingerprint = [Security.Cryptography.SHA256]::HashData(
        [Text.Encoding]::UTF8.GetBytes(
            (($userAhkManifest | ForEach-Object { "$($_.path):$($_.sha256)" }) -join "`n")
        )
    )
    $architecture = if ((Split-Path -Leaf $basePath) -match '32') { 'x86' } else { 'x64' }

    $manifest = [ordered]@{
        schemaVersion = 1
        name = $Name
        programVersion = [Diagnostics.FileVersionInfo]::GetVersionInfo($artifactPath).ProductVersion
        builtAtUtc = (Get-Date).ToUniversalTime().ToString('o')
        source = [ordered]@{
            commit = $sourceCommit
            dirty = $sourceDirty
        }
        runtime = [ordered]@{
            engine = 'AutoHotkey'
            version = $InterpreterVersion
            architecture = $architecture
            compilerVersion = $CompilerVersion
            compilerSha256 = (Get-FileHash -LiteralPath $compilerPath -Algorithm SHA256).Hash
            baseSha256 = (Get-FileHash -LiteralPath $basePath -Algorithm SHA256).Hash
        }
        userAHK = [ordered]@{
            embeddedAtBuildTime = $true
            files = $userAhkManifest
            fingerprintSha256 = [Convert]::ToHexString($userAhkFingerprint)
        }
        artifact = [ordered]@{
            file = (Split-Path -Leaf $artifactPath)
            size = (Get-Item -LiteralPath $artifactPath).Length
            sha256 = (Get-FileHash -LiteralPath $artifactPath -Algorithm SHA256).Hash
        }
    }

    $manifestPath = Join-Path $outputPath 'build-manifest.json'
    $manifestJson = $manifest | ConvertTo-Json -Depth 8
    [IO.File]::WriteAllText($manifestPath, $manifestJson + "`n", [Text.UTF8Encoding]::new($false))

    "Artifact: $artifactPath"
    "SHA256: $($manifest.artifact.sha256)"
    "Manifest: $manifestPath"
    if ($RuntimeSourceArchive) {
        & (Join-Path $PSScriptRoot 'write-release-package.ps1') -SourceDirectory $stagePath -BuildTemp $buildTemp `
            -ArtifactPath $artifactPath -ManifestPath $manifestPath -RuntimeSourceArchive $RuntimeSourceArchive
    }
} finally {
    if ([IO.Path]::GetDirectoryName((Resolve-Path -LiteralPath $buildTemp).Path) -eq $tempRoot.TrimEnd('\', '/')) {
        Remove-Item -LiteralPath $buildTemp -Recurse -Force
    }
}
