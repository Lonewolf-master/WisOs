# Opens a program in the sign-in that already shows Windows programs on the
# Linux screen. Windows allows one sign-in at a time, so a second program must
# join the first. Runs as SYSTEM, but the program gets the user's normal rights.
#   open-in-session.ps1 -Request FILE   FILE holds the program and its words as
#                                       JSON; the answer goes to FILE.done
#   open-in-session.ps1 -Check      only checks that this file is sound
param([string]$Request, [switch]$Check)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
public static class WistOS {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct StartupInfo {
        public int cb; public string reserved, desktop, title;
        public int x, y, w, h, cw, ch, fill, flags; public short show, reserved2;
        public IntPtr reserved3, stdin, stdout, stderr;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct ProcessInfo { public IntPtr process, thread; public int processId, threadId; }
    [DllImport("wtsapi32.dll", SetLastError = true)]
    static extern bool WTSQueryUserToken(int session, out IntPtr token);
    [DllImport("userenv.dll", SetLastError = true)]
    static extern bool CreateEnvironmentBlock(out IntPtr block, IntPtr token, bool inherit);
    [DllImport("userenv.dll")]
    static extern bool DestroyEnvironmentBlock(IntPtr block);
    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessAsUserW(IntPtr token, string program, StringBuilder line, IntPtr a, IntPtr b,
        bool inherit, int flags, IntPtr environment, string folder, ref StartupInfo start, out ProcessInfo made);
    public static int Open(int session, string program, string arguments) {
        IntPtr token, block;
        if (!WTSQueryUserToken(session, out token)) throw new Win32Exception();
        try {
            if (!CreateEnvironmentBlock(out block, token, false)) throw new Win32Exception();
            try {
                var start = new StartupInfo { desktop = "winsta0\\default" };
                start.cb = Marshal.SizeOf(typeof(StartupInfo));
                ProcessInfo made;
                var line = new StringBuilder("\"" + program + "\" " + arguments);
                if (!CreateProcessAsUserW(token, program, line, IntPtr.Zero, IntPtr.Zero, false, 0x400, block, null, ref start, out made))
                    throw new Win32Exception();
                CloseHandle(made.thread); CloseHandle(made.process);
                return made.processId;
            } finally { DestroyEnvironmentBlock(block); }
        } finally { CloseHandle(token); }
    }
}
'@
if ($Check) { 'sound'; exit 0 }
$line = query session | Select-String '^[ >]rdp-tcp#\d+\s+\S+\s+(\d+)' | Select-Object -First 1
function Answer($text) { Set-Content "$Request.part" $text; Move-Item "$Request.part" "$Request.done" -Force; $text }
if (-not $line) { Answer 'no program is open yet'; exit 3 }
$id = [int]$line.Matches[0].Groups[1].Value
try {
    $wanted = Get-Content $Request -Raw -Encoding UTF8 | ConvertFrom-Json
    Answer ("opened in session ${id}: process " + [WistOS]::Open($id, $wanted.program, $wanted.arguments))
} catch { Answer "failed: $_"; exit 1 }
