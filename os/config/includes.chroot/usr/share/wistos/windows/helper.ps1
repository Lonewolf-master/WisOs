# Runs hidden inside Windows for as long as WistOS is connected. Starts programs
# and reports which exist. One line per message, parts separated by tabs:
#   from WistOS:  run <app id> | open <path> | apps
#   to WistOS:    hello 1 | app <name> <app id> ... apps-end | windows <count> | failed <why>
# -Console uses the keyboard and screen in place of the serial line, for tests.
param([switch]$Console)
$ErrorActionPreference = 'Stop'
$tab = "`t"

function Get-Apps {
    # Windows' own list of everything in its Start menu, Store apps too.
    $shell = New-Object -ComObject Shell.Application
    foreach ($item in $shell.NameSpace('shell:AppsFolder').Items()) {
        if ($item.Name -match '(?i)\b(uninstall|readme|release notes|help|manual|website)\b' -or $item.Path -match '^https?:') { continue }
        "app$tab$($item.Name -replace '[\t\r\n]', ' ')$tab$($item.Path)"
    }
    'apps-end'
}
function Get-WindowCount {
    @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.Id -ne $PID -and $_.SessionId -eq $session }).Count
}
function Invoke-Request($line) {
    $word, $rest = $line -split $tab, 2
    switch ($word) {
        'run' { Start-Process 'explorer.exe' "shell:AppsFolder\$rest" }
        'open' {
            # Only files WistOS shares. Never an address on some other computer.
            if ($rest -notlike '\\tsclient\*' -or $rest -match '\\\.\.(\\|$)') { throw "not a shared file: $rest" }
            Start-Process -FilePath $rest
        }
        'apps' { Get-Apps }
        default { throw "unknown request: $word" }
    }
}

$session = (Get-Process -Id $PID).SessionId
if ($Console) {
    function Send($text) { [Console]::Out.WriteLine($text) }
    Send "hello${tab}1"
    while ($null -ne ($line = [Console]::In.ReadLine())) {
        try { Invoke-Request $line | ForEach-Object { Send $_ } } catch { Send "failed$tab$($_.Exception.Message)" }
        Send "windows$tab$(Get-WindowCount)"
    }
    return
}

$port = New-Object System.IO.Ports.SerialPort 'COM1', 115200
$port.Encoding = New-Object System.Text.UTF8Encoding $false
$port.NewLine = "`n"
$port.ReadTimeout = 1000
$port.Open()
function Send($text) { $port.WriteLine($text) }
$hello = Get-Date
$known = ''
$count = -1
$next = Get-Date
while ($true) {
    # Again and again: a hello is lost when nobody listens at that moment.
    if ((Get-Date) -ge $hello) { Send "hello${tab}1"; Send "windows$tab$(Get-WindowCount)"; $hello = (Get-Date).AddSeconds(5) }
    $line = $null
    try { $line = $port.ReadLine() } catch [System.TimeoutException] { }
    if ($line) {
        try { Invoke-Request $line.TrimEnd("`r") | ForEach-Object { Send $_ } } catch { Send "failed$tab$($_.Exception.Message -replace '\s+', ' ')" }
    }
    $now = Get-WindowCount
    if ($now -ne $count) { $count = $now; Send "windows$tab$count" }
    # New and removed programs reach the Start menu within a minute.
    if ((Get-Date) -ge $next) {
        $list = @(Get-Apps)
        if (($list -join "`n") -ne $known) { $known = $list -join "`n"; $list | ForEach-Object { Send $_ } }
        $next = (Get-Date).AddMinutes(1)
    }
}
