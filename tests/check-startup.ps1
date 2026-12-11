param(
    [Parameter(Mandatory)][string]$Interpreter,
    [switch]$MigrationChecks,
    [switch]$SparseSettings,
    [switch]$Compiled
)

$ErrorActionPreference = 'Stop'
$Interpreter = (Resolve-Path -LiteralPath $Interpreter).Path
if ($Compiled -and $MigrationChecks) {
    throw 'MigrationChecks are compiled into the source test build and cannot be injected into a release EXE'
}
$entry = if ($Compiled) {
    ''
} else {
    (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../Capslock++.ahk')).Path
}
$checks = if ($MigrationChecks) {
    Join-Path $PSScriptRoot 'check-migration.ahk'
} else {
    ''
}

if (!$Compiled) {
    $info = [Diagnostics.ProcessStartInfo]::new($Interpreter)
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    foreach ($argument in @('/ErrorStdOut=UTF-8', '/Validate')) {
        $info.ArgumentList.Add($argument)
    }
    if ($checks) {
        $info.ArgumentList.Add('/include')
        $info.ArgumentList.Add($checks)
    }
    $info.ArgumentList.Add($entry)
    $validator = [Diagnostics.Process]::Start($info)
    try {
        $output = $validator.StandardOutput.ReadToEndAsync()
        $errors = $validator.StandardError.ReadToEndAsync()
        if (!$validator.WaitForExit(10000)) {
            $validator.Kill()
            throw 'AutoHotkey validation timed out'
        }
        if ($validator.ExitCode -ne 0 -or $output.Result -or $errors.Result) {
            throw "AutoHotkey validation failed ($($validator.ExitCode))`n$($output.Result)$($errors.Result)"
        }
    } finally {
        $validator.Dispose()
    }
}

# A private desktop makes suspended hotkeys and hidden GUI windows independent of the active desktop.
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class CapsLockPlusStartup {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct StartupInfo {
        public int Size;
        public string Reserved, Desktop, Title;
        public int X, Y, Width, Height, Columns, Rows, Attribute, Flags;
        public short Show, ReservedSize;
        public IntPtr ReservedInfo, Input, Output, Error;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessInfo {
        public IntPtr Process, Thread;
        public int ProcessId, ThreadId;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr mode,
        uint flags, uint access, IntPtr attributes);
    [DllImport("user32.dll")]
    private static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool CreateProcess(string executable, StringBuilder commandLine,
        IntPtr processAttributes, IntPtr threadAttributes, bool inheritHandles, uint flags,
        IntPtr environment, string directory, ref StartupInfo startup, out ProcessInfo process);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool GetExitCodeProcess(IntPtr handle, out uint code);
    [DllImport("kernel32.dll")]
    private static extern bool TerminateProcess(IntPtr handle, uint code);
    [DllImport("kernel32.dll")]
    private static extern bool CloseHandle(IntPtr handle);

    public static uint Run(string executable, string entry, string directory, string name, string checks, bool compiled) {
        IntPtr desktop = CreateDesktop(name, IntPtr.Zero, IntPtr.Zero, 0, 0x01FF, IntPtr.Zero);
        if (desktop == IntPtr.Zero) throw new Win32Exception();
        try {
            var startup = new StartupInfo { Size = Marshal.SizeOf(typeof(StartupInfo)), Desktop = name };
            var command = new StringBuilder(string.Format("\"{0}\"", executable));
            if (!compiled) {
                command.Append(" /ErrorStdOut");
                if (checks.Length > 0) command.AppendFormat(" /include \"{0}\"", checks);
                command.AppendFormat(" \"{0}\"", entry);
            }
            command.AppendFormat(" --check-startup \"{0}\"", directory);
            if (!compiled && checks.Length > 0) command.Append(" --run-checks");
            ProcessInfo process;
            if (!CreateProcess(executable, command, IntPtr.Zero, IntPtr.Zero, false, 0x08000000,
                IntPtr.Zero, directory, ref startup, out process))
                throw new Win32Exception();
            try {
                uint wait = WaitForSingleObject(process.Process, 15000);
                if (wait == 258) {
                    TerminateProcess(process.Process, 1);
                    WaitForSingleObject(process.Process, 5000);
                    throw new TimeoutException("Private-desktop startup timed out");
                }
                if (wait != 0) throw new Win32Exception();
                uint code;
                if (!GetExitCodeProcess(process.Process, out code)) throw new Win32Exception();
                return code;
            } finally {
                CloseHandle(process.Thread);
                CloseHandle(process.Process);
            }
        } finally {
            CloseDesktop(desktop);
        }
    }
}
'@

$name = 'CapsLockPlusCheck-' + [Guid]::NewGuid().ToString('N')
$scratch = (New-Item -ItemType Directory -Path ([IO.Path]::Combine([IO.Path]::GetTempPath(), $name))).FullName
if ($SparseSettings) {
    [IO.File]::WriteAllText((Join-Path $scratch 'CapsLock+settings.ini'), "[Global]`r`nautostart=0`r`n")
}
$result = [CapsLockPlusStartup]::Run($Interpreter, $entry, $scratch, $name, $checks, [bool]$Compiled)
$logPath = Join-Path $scratch 'startup-check.log'
$log = if (Test-Path -LiteralPath $logPath) { Get-Content -Raw -LiteralPath $logPath } else { '' }
if ($result -ne 0 -or $log.Trim() -notmatch ('^CAPSLOCK_PLUS_STARTUP_OK 2\.[^ ]+ ' + [Regex]::Escape($name) + '$')) {
    throw "Controlled startup failed ($result) in $scratch`n$log"
}
foreach ($filename in @('CapsLock+settings.ini', 'CapsLock+settingsDemo.ini', 'CapsLock+winsInfosRecorder.ini')) {
    if (!(Test-Path -LiteralPath (Join-Path $scratch $filename) -PathType Leaf)) {
        throw "Controlled startup did not produce $filename"
    }
}
$log.Trim()
"Test files: $scratch"
