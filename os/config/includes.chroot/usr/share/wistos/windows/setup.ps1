# Prepares Windows once, right after it is installed. Runs from the answers disc
# as administrator, then tells WistOS over the serial line and shuts down.
$ErrorActionPreference = 'Stop'
$folder = 'C:\ProgramData\WistOS'

function Set-Setting($path, $name, $value) {
    if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
    New-ItemProperty -Path $path -Name $name -Value $value -PropertyType DWord -Force | Out-Null
}
function Send-Line($text) {
    $line = New-Object System.IO.Ports.SerialPort 'COM1', 115200
    $line.Open()
    $line.Write("$text`n")
    Start-Sleep -Milliseconds 500
    $line.Close()
}

try {
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    Copy-Item (Join-Path $PSScriptRoot 'helper.ps1') $folder -Force
    # Programs run as this user. Without this, one could change the helper.
    icacls $folder /inheritance:r /grant '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null

    # Single program windows over Remote Desktop, for programs WistOS names.
    $server = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server'
    $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
    Set-Setting $server 'fDenyTSConnections' 0
    Set-Setting "$server\WinStations\RDP-Tcp" 'UserAuthentication' 1
    Set-Setting $policy 'fAllowUnlistedRemotePrograms' 1
    # Never end the session by itself: programs may hold unsaved work.
    Set-Setting $policy 'MaxDisconnectionTime' 0
    Set-Setting $policy 'MaxIdleTime' 0
    # Only the PC that runs Windows can reach it: QEMU's own address.
    New-NetFirewallRule -DisplayName 'WistOS' -Direction Inbound -Protocol TCP -LocalPort 3389 -RemoteAddress 10.0.2.2 -Action Allow | Out-Null

    # Questions about administrator rights appear as a normal window. On
    # Windows' separate screen for them, nobody would see them.
    Set-Setting 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'PromptOnSecureDesktop' 0

    # WistOS pauses Windows itself.
    powercfg /hibernate off
    foreach ($what in 'standby-timeout-ac', 'monitor-timeout-ac') { powercfg /change $what 0 }

    # After a pause the clock in Windows is behind. Look at the time often.
    Set-Setting 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\NtpClient' 'SpecialPollInterval' 900
    Set-Service W32Time -StartupType Automatic

    # From now on only WistOS signs in, with the password it keeps.
    $logon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    Set-ItemProperty $logon 'AutoAdminLogon' '0'
    Remove-ItemProperty $logon 'DefaultPassword' -ErrorAction SilentlyContinue

    Send-Line 'wistos-ready'
    shutdown.exe /s /t 5
} catch {
    Send-Line ("wistos-failed " + ($_.Exception.Message -replace '\s+', ' '))
}
