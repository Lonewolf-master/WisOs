#!/bin/bash
# Does the PC understand what somebody says? With the real engine and the real speech file.
#   docker run --rm -v "$PWD:/w:ro" debian:trixie /w/components/speech/tests/real.sh
set -euo pipefail
apt-get update -qq
apt-get install -y -qq --no-install-recommends git ca-certificates curl cmake make g++ cargo rustc time >/dev/null
/w/components/speech/whisper.sh /
cp -r /w/components/engine /tmp/engine
/tmp/engine/build.sh /
echo "INFO  the engine: $(du -sh /usr/lib/wisos/speech | cut -f1)"; ls /usr/lib/wisos/speech
tool=/usr/lib/wisos/shell-speech
status=0
say() { if "${@:2}"; then echo "ok    $1"; else echo "FAIL  $1"; status=1; fi; }
export HOME=/tmp/home; mkdir -p "$HOME"
say "without the speech file it says so" test "$("$tool" hear /none | tail -n 1)" = "trouble file"
"$tool" fetch | tail -n 1 >/tmp/got
say "the speech file arrives, and its sum is right" grep -qx ready /tmp/got
# President Kennedy in 1961: eleven seconds, free for everybody.
curl -fsSL -o /tmp/kennedy.wav https://raw.githubusercontent.com/ggml-org/whisper.cpp/96ec4d9823e9d0211944172da35f9f29134af990/samples/jfk.wav
/usr/bin/time -f "INFO  eleven seconds of speech: %e s, %M KB" "$tool" hear /tmp/kennedy.wav >/tmp/heard
cat /tmp/heard
say "it understands a speech" grep -qi 'ask what you can do for your country' /tmp/heard
# Two seconds of nothing, as a WAV file.
{ printf 'RIFF\044\372\000\000WAVEfmt \020\000\000\000\001\000\001\000\200\076\000\000\000\175\000\000\002\000\020\000data\000\372\000\000'; head -c 64000 /dev/zero; } >/tmp/silence.wav
"$tool" hear /tmp/silence.wav | tee /tmp/quiet
say "silence does not become words" grep -qx nothing /tmp/quiet
# An older processor must not crash: the plainest part alone.
mkdir /tmp/old && cp -a /usr/lib/wisos/speech/. /tmp/old/ && find /tmp/old -name 'libggml-cpu-*' ! -name '*x64*' -delete
if [[ $(uname -m) == x86_64 ]]; then
    /usr/bin/time -f "INFO  on the oldest kind of processor: %e s" env WISOS_SPEECH=/tmp/old/whisper-cli "$tool" hear /tmp/kennedy.wav >/tmp/slow
    say "it also works on the oldest processors" grep -qi 'your country' /tmp/slow
fi
printf 'Hello.' | "$tool" keep text >/tmp/kept; cat /tmp/kept
say "the text becomes a file" grep -q '^kept ".*/Spoken/Spoken .*\.txt"$' /tmp/kept
exit $status
