#requires -Version 7.2

[CmdletBinding()]
param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$rootPath = (Resolve-Path -LiteralPath $Root).Path
$trackedFiles = & git -C $rootPath ls-files --cached --others --exclude-standard
if ($LASTEXITCODE -ne 0) {
    throw "Unable to enumerate source files under $rootPath"
}

$extensions = @(
    '.ahk', '.cmd', '.bat', '.js', '.json', '.ini', '.ps1',
    '.toml', '.yaml', '.yml'
)
$files = foreach ($relativePath in $trackedFiles) {
    if ($relativePath -eq 'tests/check-source-safety.ps1') {
        continue
    }

    $extension = [IO.Path]::GetExtension($relativePath).ToLowerInvariant()
    if ($extensions -notcontains $extension) {
        continue
    }

    $fullPath = Join-Path $rootPath $relativePath
    if (Test-Path -LiteralPath $fullPath -PathType Leaf) {
        Get-Item -LiteralPath $fullPath
    }
}

$rules = @(
    @{
        Name = 'legacy Youdao free endpoint'
        Pattern = [regex]::new(
            'dict\.youdao\.com/jsonapi_s|keyfrom\s*=\s*webdict',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase
        )
    },
    @{
        Name = 'credential-like literal'
        Pattern = [regex]::new(
            '\b(?:api[_-]?key|apikey|app[_-]?key|app[_-]?secret|client[_-]?secret|access[_-]?token|auth[_-]?token|password|passwd)\b\s*(?::=|=|:)\s*["''][^"''\r\n]{8,}["'']',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase
        )
    },
    @{
        Name = 'well-known token format'
        Pattern = [regex]::new(
            '\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-(?:proj-)?[A-Za-z0-9_-]{20,}|AKIA[0-9A-Z]{16})\b'
        )
    }
)

$findings = [Collections.Generic.List[string]]::new()
foreach ($file in $files) {
    $relativePath = [IO.Path]::GetRelativePath($rootPath, $file.FullName)
    $lineNumber = 0
    foreach ($line in [IO.File]::ReadLines($file.FullName)) {
        $lineNumber++
        foreach ($rule in $rules) {
            if ($rule.Pattern.IsMatch($line)) {
                $findings.Add("${relativePath}:${lineNumber} [$($rule.Name)]")
            }
        }
    }
}

if ($findings.Count -gt 0) {
    $findings | ForEach-Object { Write-Host $_ }
    throw "Source safety scan found $($findings.Count) issue(s)"
}

Write-Host "Source safety checks passed ($($files.Count) files scanned)."
