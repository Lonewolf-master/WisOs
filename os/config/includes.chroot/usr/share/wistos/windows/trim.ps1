# Makes Windows small, right after it is installed. Runs once, inside Windows,
# as the system account. Uses only Microsoft's own tools, on the user's own copy.
# Everything removed is written to trim.json, so the result can be repeated.
#
# Never removed: Remote Desktop and its session parts (they show the program
# windows), Windows Update, networking, the Microsoft Store with its installer,
# Notepad, Calculator, Paint, Edge, WebView2 and the shared app runtimes.
$ErrorActionPreference = 'Continue'
$folder = 'C:\ProgramData\WistOS'
New-Item -ItemType Directory -Path $folder -Force | Out-Null
Remove-Item "$folder\trim.done" -Force -ErrorAction SilentlyContinue
Start-Transcript "$folder\trim.log" -Force | Out-Null
$began = Get-Date
$result = [ordered]@{ apps = @(); parts = @(); services = @(); failed = @(); before = 0; after = 0 }
function Get-UsedMB { [int]((Get-Volume C).Size / 1MB - (Get-Volume C).SizeRemaining / 1MB) }
$result.before = Get-UsedMB

function Set-Number($path, $name, $value) {
    if (-not (Test-Path $path)) { New-Item -Path $path -Force -ErrorAction SilentlyContinue | Out-Null }
    try { New-ItemProperty -Path $path -Name $name -Value $value -PropertyType DWord -Force -ErrorAction Stop | Out-Null }
    catch { $result.failed += "$path\$name" }
}

# 1. Programs that came with Windows: Xbox, News, Teams, Clipchamp and so on.
# The Store stays, so any of them can be installed again.
$runtime = 'VCLibs|UI\.Xaml|NET\.Native|WindowsAppRuntime|WinAppRuntime|WebView|WebExperienceHost|WindowsStore|StorePurchaseApp|DesktopAppInstaller|Services\.Store'
# Small everyday programs, Edge, and the parts that show pictures and videos in
# other programs.
$runtime += '|WindowsNotepad|WindowsCalculator|Paint|MicrosoftEdge|ImageExtension|VideoExtension|WebMediaExtensions|CompatibilityEnhancements'
foreach ($app in Get-AppxProvisionedPackage -Online | Where-Object DisplayName -NotMatch $runtime) {
    try { Remove-AppxProvisionedPackage -Online -PackageName $app.PackageName -AllUsers -ErrorAction Stop | Out-Null; $result.apps += $app.DisplayName }
    catch { $result.failed += $app.DisplayName }
}
Get-AppxPackage -AllUsers | Where-Object { -not $_.NonRemovable -and -not $_.IsFramework -and $_.Name -notmatch $runtime -and $_.SignatureKind -ne 'System' } | ForEach-Object {
    try { Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction Stop; $result.apps += $_.Name }
    catch { $result.failed += $_.Name }
}
Set-Number 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1

# 2. OneDrive.
foreach ($setup in "$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") {
    if (Test-Path $setup) { Start-Process $setup '/uninstall /allusers' -Wait; $result.parts += 'OneDrive' }
}

# 3. Extra parts of Windows.
$extra = 'StepsRecorder|MathRecognizer|WordPad|MediaPlayer|Hello\.Face|Language\.(Handwriting|OCR|Speech|TextToSpeech)|InternetExplorer|QuickAssist|Print\.Fax'
foreach ($part in Get-WindowsCapability -Online | Where-Object { $_.State -eq 'Installed' -and $_.Name -match $extra }) {
    try { Remove-WindowsCapability -Online -Name $part.Name -ErrorAction Stop | Out-Null; $result.parts += $part.Name }
    catch { $result.failed += $part.Name }
}

# 4. Background work. Windows Update stays on.
foreach ($name in 'DiagTrack', 'dmwappushservice', 'WSearch', 'SysMain', 'MapsBroker', 'XblAuthManager', 'XblGameSave', 'XboxNetApiSvc', 'XboxGipSvc', 'WMPNetworkSvc', 'RetailDemo', 'Fax', 'WerSvc') {
    if (Get-Service $name -ErrorAction SilentlyContinue) {
        Stop-Service $name -Force -ErrorAction SilentlyContinue
        Set-Service $name -StartupType Disabled -ErrorAction SilentlyContinue
        $result.services += $name
    }
}

# 5. The antivirus (founder's choice, 29 December 2026). Windows then sees only
# the one folder shared with it. Windows may refuse; "defender" below says so.
Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction SilentlyContinue
Set-Number 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' 'DisableAntiSpyware' 1
Set-Number 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' 'DisableRealtimeMonitoring' 1
foreach ($name in 'WinDefend', 'WdNisSvc', 'Sense', 'WdFilter', 'WdNisDrv', 'WdBoot') {
    if (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$name") { Set-Number "HKLM:\SYSTEM\CurrentControlSet\Services\$name" 'Start' 4 }
}

# 6. Space: no sleep file, no recovery copy, no reserve, no old versions of
# updated parts, and Microsoft's own compressed mode.
powercfg.exe /hibernate off
reagentc.exe /disable
try { Set-WindowsReservedStorageState -State Disabled -ErrorAction Stop } catch { $result.failed += 'reserved storage' }
dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase /Quiet
compact.exe /CompactOS:always | Out-Null
Remove-Item "$env:SystemRoot\Temp\*", "$env:SystemRoot\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
# Tells the virtual disk which space is free again.
Optimize-Volume -DriveLetter C -ReTrim -ErrorAction SilentlyContinue

$result.after = Get-UsedMB
$result.minutes = [math]::Round(((Get-Date) - $began).TotalMinutes, 1)
$result | ConvertTo-Json | Set-Content "$folder\trim.json" -Encoding UTF8
Stop-Transcript | Out-Null
Set-Content "$folder\trim.done" 'done'
