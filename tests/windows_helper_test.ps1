# Checks the scripts that live inside Windows. Uses Windows PowerShell 5.1, as
# a fresh Windows 11 has. The settings in setup.ps1 are only read, not applied.
$ErrorActionPreference = 'Stop'
$scripts = Join-Path $PSScriptRoot '..\os\config\includes.chroot\usr\share\wistos\windows'
$tab = "`t"
$failed = 0
function Check($name, $good) {
    if ($good) { "ok    $name" } else { "FAIL  $name"; $script:failed++ }
}

foreach ($file in Get-ChildItem $scripts -Filter *.ps1) {
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors) | Out-Null
    Check "$($file.Name) has no mistakes in its language" ($errors.Count -eq 0)
    $errors
}

$file = Join-Path $env:TEMP 'wistos test.txt'
'hello' | Set-Content $file
$requests = "apps", "open${tab}C:\Windows\System32\calc.exe", "open${tab}\\tsclient\Documents\..\..\x.exe", "open${tab}\\other\share\x.exe", "nonsense"
$out = @($requests | powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $scripts 'helper.ps1') -Console)
$out | Select-Object -First 60
Check 'says hello first' ($out[0] -eq "hello${tab}1")
$apps = @($out | Where-Object { $_ -like "app$tab*" })
Check 'lists the programs' ($apps.Count -gt 3 -and $out -contains 'apps-end')
Check 'each program has a name and an id' (@($apps | Where-Object { ($_ -split $tab).Count -ne 3 }).Count -eq 0)
Check 'refuses files WistOS does not share' (@($out | Where-Object { $_ -like "failed${tab}not a shared file*" }).Count -eq 3)
Check 'refuses unknown requests' (@($out | Where-Object { $_ -like "failed${tab}unknown request*" }).Count -eq 1)
Check 'counts windows' (@($out | Where-Object { $_ -match "^windows$tab\d+$" }).Count -eq 5)
exit $failed
