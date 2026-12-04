#requires -Version 7.2
using namespace System.Reflection.PortableExecutable

param([Parameter(Mandatory)][string]$Path)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Resource directory offsets are relative to its root; data entries contain RVAs.
function Get-VersionDataEntry([int]$Offset, [int]$Level) {
    $entries = $resourceSection.GetReader($Offset, $directory.Size - $Offset)
    $entries.Offset = 12
    $count = [int]$entries.ReadUInt16() + $entries.ReadUInt16()
    for ($i = 0; $i -lt $count; $i++) {
        $id = $entries.ReadUInt32()
        $target = $entries.ReadInt32()
        if ($Level -eq 0 -and $id -ne 16) { continue } # RT_VERSION
        if ($Level -lt 2) {
            if ($target -ge 0) { throw 'Expected a PE resource subdirectory' }
            Get-VersionDataEntry ($target -band [int]::MaxValue) ($Level + 1)
        } else {
            if ($target -lt 0 -or $target -gt $directory.Size - 16) { throw 'Invalid PE resource data entry' }
            $data = $resourceSection.GetReader($target, 16)
            [DirectoryEntry]::new($data.ReadInt32(), $data.ReadInt32())
        }
    }
}

# Return the next DWORD boundary inside this block. Defer writes until every
# version resource has been validated; bytes outside these gaps are never written.
function Get-AlignedOffset([int]$Offset, [int]$End) {
    $next = [Math]::Min(($Offset + 3) -band (-4), $End)
    for ($i = $Offset; $i -lt $next; $i++) {
        if ($version[$i] -ne 0) { $padding.Add($fileOffset + $i) }
    }
    return $next
}

function Read-VersionBlock([int]$Start, [int]$Limit, [int]$Depth) {
    # A version tree descends through StringFileInfo/StringTable/String at most.
    if ($Depth -gt 3 -or $Limit - $Start -lt 8) { throw 'Invalid version block header' }
    $end = $Start + [BitConverter]::ToUInt16($version, $Start)
    $valueLength = [int][BitConverter]::ToUInt16($version, $Start + 2)
    $type = [BitConverter]::ToUInt16($version, $Start + 4)
    if ($end -gt $Limit -or $end -lt $Start + 8 -or $type -gt 1) { throw 'Invalid version block bounds or type' }

    $keyStart = $Start + 6
    $keyEnd = $keyStart
    while ($keyEnd + 2 -le $end -and [BitConverter]::ToUInt16($version, $keyEnd) -ne 0) {
        $keyEnd += 2
    }
    if ($keyEnd + 2 -gt $end) { throw 'Unterminated version block key' }
    if ($Depth -eq 0) {
        if ([Text.Encoding]::Unicode.GetString($version, $keyStart, $keyEnd - $keyStart) -cne 'VS_VERSION_INFO') {
            throw 'Invalid version resource root'
        }
    } elseif ($type -eq 1) {
        $valueLength *= 2 # Text lengths count UTF-16 code units; binary lengths count bytes.
    }

    $valueStart = Get-AlignedOffset ($keyEnd + 2) $end
    $valueEnd = $valueStart + $valueLength
    if ($valueEnd -gt $end) { throw 'Version value exceeds its block' }
    $child = Get-AlignedOffset $valueEnd $end
    while ($child -lt $end) {
        $childEnd = Read-VersionBlock $child $end ($Depth + 1)
        $child = Get-AlignedOffset $childEnd $end
    }
    return $end
}

$stream = [IO.File]::Open((Convert-Path -LiteralPath $Path), 'Open', 'ReadWrite', 'None')
try {
    $image = [PEReader]::new($stream, [PEStreamOptions]::LeaveOpen)
    try {
        $directory = $image.PEHeaders.PEHeader.ResourceTableDirectory
        if ($directory.Size -eq 0) { return }
        $resourceSection = $image.GetSectionData($directory.RelativeVirtualAddress)
        $padding = [Collections.Generic.List[int]]::new()
        foreach ($entry in Get-VersionDataEntry 0 0) {
            $fileOffset = 0
            if (!$image.PEHeaders.TryGetDirectoryOffset($entry, [ref]$fileOffset)) { throw 'Invalid version resource RVA' }
            $reader = $image.GetSectionData($entry.RelativeVirtualAddress).GetReader(0, $entry.Size)
            $version = $reader.ReadBytes($entry.Size)
            $null = Read-VersionBlock 0 $version.Length 0
        }
    } finally {
        $image.Dispose()
    }
    foreach ($offset in $padding) {
        $stream.Position = $offset
        $stream.WriteByte(0)
    }
} finally {
    $stream.Dispose()
}
