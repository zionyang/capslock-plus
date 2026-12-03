#requires -Version 7.2

param(
    [Parameter(Mandatory)][string]$Compiler,
    [Parameter(Mandatory)][string]$Base
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testRoot = Join-Path $tempRoot ('CapsLockPlus-Eol-' + [guid]::NewGuid().ToString('N'))
$source = Join-Path $testRoot 'source'
[IO.Directory]::CreateDirectory($testRoot) | Out-Null
try {
    & git clone --quiet --local --no-hardlinks -- $repoRoot $source
    if ($LASTEXITCODE -ne 0) { throw 'Unable to clone the local test source' }
    $build = Join-Path $source 'tools/build-release.ps1'
    Copy-Item -LiteralPath (Join-Path $repoRoot 'tools/build-release.ps1') -Destination $build

    # FileInstall embeds the input verbatim, so the EXE can report what Ahk2Exe actually read.
    [IO.File]::WriteAllText((Join-Path $source 'CapsLock+.ahk'), @'
#Requires AutoHotkey v2.0
#NoTrayIcon
#Include %A_ScriptDir%\userAHK\translate.ahk
try {
    FileInstall("userAHK\translate.ahk", A_Args[1], 1)
} catch {
    ExitApp(1)
}
ExitApp(0)
'@)
    $file = Join-Path $source 'userAHK/translate.ahk'
    $encoding = [Text.UTF8Encoding]::new($true)
    $canonical = "; 换行测试`r`n; no final newline"
    $bytes = [byte[]]($encoding.GetPreamble() + $encoding.GetBytes($canonical))
    $expected = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))
    $fingerprints = foreach ($style in 'LF', 'CRLF') {
        $text = if ($style -eq 'LF') { $canonical.Replace("`r`n", "`n") } else { $canonical }
        [IO.File]::WriteAllText($file, $text, $encoding)
        $before = (Get-FileHash -LiteralPath $file).Hash
        $out = Join-Path $testRoot $style
        & $build -Compiler $Compiler -Base $Base -OutputDirectory $out -AllowDirty | Out-Host
        $manifest = Get-Content -LiteralPath (Join-Path $out 'build-manifest.json') -Raw | ConvertFrom-Json
        $record = @($manifest.userAHK.files | Where-Object path -CEQ 'userAHK/translate.ahk')

        $extracted = Join-Path $out 'extracted.ahk'
        $process = Start-Process -FilePath (Join-Path $out 'CapsLock+.exe') -ArgumentList ('"{0}"' -f $extracted) `
            -WorkingDirectory $out -WindowStyle Hidden -PassThru
        if (!$process.WaitForExit(10000)) {
            $process.Kill()
            throw "$style test EXE timed out"
        }
        if ($process.ExitCode -ne 0) { throw "$style extraction failed (exit $($process.ExitCode))" }
        $actual = (Get-FileHash -LiteralPath $extracted).Hash
        if ($actual -cne $expected) {
            throw "$style build embedded $actual, expected $expected"
        }
        if ($record.Count -ne 1 -or $record[0].sha256 -cne $expected -or (Get-FileHash -LiteralPath $file).Hash -cne $before) {
            throw "$style build recorded the wrong SHA-256 or changed the source"
        }
        $manifest.userAHK.fingerprintSha256
    }
    if ($fingerprints[0] -cne $fingerprints[1]) { throw 'userAHK fingerprints differ' }
    'LF and CRLF builds embedded and recorded identical userAHK bytes.'
} finally {
    if ([IO.Path]::GetDirectoryName((Resolve-Path -LiteralPath $testRoot).Path) -eq $tempRoot.TrimEnd('\', '/')) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
