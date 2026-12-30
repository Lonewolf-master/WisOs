# Runs inside the Windows sign-in that shows programs. Records the microphone
# for three seconds, then plays one of Windows' own sounds. The result goes to
# C:\Users\Public\sound.txt.
$answer = 'C:\Users\Public\sound.txt'
$file = 'C:\Users\Public\mic.wav'
Remove-Item $answer, $file -Force -ErrorAction SilentlyContinue
try {
    Add-Type -Namespace WisOs -Name Sound -MemberDefinition '[DllImport("winmm.dll", CharSet = CharSet.Unicode)] public static extern int mciSendStringW(string command, System.Text.StringBuilder answer, int size, System.IntPtr window);'
    foreach ($step in 'open new type waveaudio alias mic', 'set mic time format ms bitspersample 16 channels 1 samplespersec 22050 bytespersec 44100 alignment 2', 'record mic', 'wait', 'stop mic', "save mic $file", 'close mic') {
        if ($step -eq 'wait') { Start-Sleep 4; continue }
        $code = [WisOs.Sound]::mciSendStringW($step, $null, 0, [IntPtr]::Zero)
        if ($code) { throw "$step gave error $code" }
    }
    # Skip the start: the first moments may be silent.
    $bytes = [IO.File]::ReadAllBytes($file)
    $loudest = 0; $turns = 0; $before = 0; $count = 0
    for ($i = $bytes.Length - 44100; $i -lt $bytes.Length - 1; $i += 2) {
        $now = [BitConverter]::ToInt16($bytes, $i)
        if ([math]::Abs([int]$now) -gt $loudest) { $loudest = [math]::Abs([int]$now) }
        if (($now -ge 0) -ne ($before -ge 0)) { $turns++ }
        $before = $now; $count++
    }
    $text = "microphone loudest $loudest tone $([int]($turns / 2 / ($count / 22050)))"
} catch { $text = "microphone failed: $_" }
Set-Content "$answer.part" $text
(New-Object Media.SoundPlayer 'C:\Windows\Media\Alarm01.wav').PlaySync()
Move-Item "$answer.part" $answer -Force
