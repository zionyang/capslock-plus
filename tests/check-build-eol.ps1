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
    $normalizer = Join-Path $source 'tools/clear-version-padding.ps1'
    Copy-Item -LiteralPath (Join-Path $repoRoot 'tools/clear-version-padding.ps1') -Destination $normalizer

    # FileInstall embeds the input verbatim, so the EXE can report what Ahk2Exe actually read.
    [IO.File]::WriteAllText((Join-Path $source 'Capslock++.ahk'), @'
#Requires AutoHotkey v2.0
#NoTrayIcon
;@Ahk2Exe-SetDescription Capslock++ padding test
;@Ahk2Exe-SetVersion 1.2.3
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
    $firstExeHash = $null
    $fingerprints = foreach ($style in 'LF', 'CRLF') {
        $text = if ($style -eq 'LF') { $canonical.Replace("`r`n", "`n") } else { $canonical }
        [IO.File]::WriteAllText($file, $text, $encoding)
        $before = (Get-FileHash -LiteralPath $file).Hash
        $out = Join-Path $testRoot $style
        & $build -Compiler $Compiler -Base $Base -OutputDirectory $out -AllowDirty | Out-Host
        $manifest = Get-Content -LiteralPath (Join-Path $out 'build-manifest.json') -Raw | ConvertFrom-Json
        if ($manifest.programVersion -cne '1.2.3') { throw "$style manifest lost the compiled product version" }
        $record = @($manifest.userAHK.files | Where-Object path -CEQ 'userAHK/translate.ahk')
        $exe = Join-Path $out 'Capslock++.exe'
        $exeHash = (Get-FileHash -LiteralPath $exe).Hash
        if ($exeHash -cne $manifest.artifact.sha256) { throw "$style manifest does not match the final EXE" }
        if ($firstExeHash -and $firstExeHash -cne $exeHash) { throw 'LF and CRLF builds produced different EXEs' }
        $firstExeHash = $exeHash

        # Use the root key and fixed-info signature as an independent probe of the finished EXE.
        # Its offset changes with the fixture; the padded root must already be canonical.
        $probe = [IO.File]::ReadAllBytes($exe)
        $rootKey = [Text.Encoding]::Unicode.GetBytes("VS_VERSION_INFO`0")
        $marker = [byte[]]($rootKey + @(0, 0, 0xBD, 0x04, 0xEF, 0xFE))
        $binary = [Text.Encoding]::Latin1.GetString($probe)
        $keyOffset = $binary.IndexOf([Text.Encoding]::Latin1.GetString($marker), [StringComparison]::Ordinal)
        if ($keyOffset -lt 0) { throw "$style version root has missing or nonzero padding" }
        $probe[$keyOffset + $rootKey.Length] = 0xA5
        $probePath = Join-Path $out 'padding-probe.exe'
        [IO.File]::WriteAllBytes($probePath, $probe)
        & $normalizer -Path $probePath
        if ((Get-FileHash -LiteralPath $probePath).Hash -cne $exeHash) { throw 'Padding probe did not reproduce the final EXE' }
        if ([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileDescription -cne 'Capslock++ padding test') {
            throw 'Version resource lost its FileDescription'
        }

        $extracted = Join-Path $out 'extracted.ahk'
        $process = Start-Process -FilePath $exe -ArgumentList ('"{0}"' -f $extracted) `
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
    'LF and CRLF builds embedded identical userAHK bytes and recorded the same final EXE SHA-256.'
} finally {
    if ([IO.Path]::GetDirectoryName((Resolve-Path -LiteralPath $testRoot).Path) -eq $tempRoot.TrimEnd('\', '/')) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
