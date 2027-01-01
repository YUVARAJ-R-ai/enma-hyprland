#!/usr/bin/env bash
# A private sound system without any device. It lives in this test's own XDG_RUNTIME_DIR, so the real one is never touched.
pw=$(dirname "$(readlink -f "$(command -v pw-cli)")"); wp=$(dirname "$(readlink -f "$(command -v wpctl)")")
id() { pw-cli ls Node | awk -v n="\"$1\"" '/^\tid /{i=$2+0} /node.name/ && $3==n {print i}'; }
add() { pw-cli create-node adapter "{ factory.name=support.null-audio-sink node.name=$1 node.description=\"$1\" media.class=Audio/Sink object.linger=true audio.position=[FL FR] priority.session=$2 }" >/dev/null; }
case "$1" in
  start)
    [ -x "$pw/pipewire" ] && [ -x "$wp/wireplumber" ] || { echo missing; exit 0; }
    parent=$PPID
    "$pw/pipewire" 2>/dev/null & sleep .6; "$wp/wireplumber" -p policy 2>/dev/null & sleep 1
    add alsa_output.pci-0.analog-stereo 1009; add alsa_output.pci-1.hdmi-stereo 600; sleep .5
    wpctl set-default "$(id alsa_output.pci-0.analog-stereo)"
    python3 -c 'import sys, wave; w = wave.open(sys.argv[1], "wb"); w.setparams((2, 2, 48000, 0, "NONE", "")); w.writeframes(bytes(12000000))' "$OS_RISE_TMP/silence.wav"
    pw-play "$OS_RISE_TMP/silence.wav" 2>/dev/null &   # a minute of a silent song
    echo ready
    while kill -0 "$parent" 2>/dev/null; do sleep .5; done   # the test is over (also when it crashed): take it all down
    kill -9 $(jobs -p) ;;
  in) add "$2" 1009; sleep .3; wpctl set-volume "$(id "$2")" 1.6 ;;
  out) pw-cli destroy "$(id "$2")" ;;
  playing) pw-link -l | awk '/^[^ ]/{t=$1} /\|<-.*pw-play/{split(t,a,":"); print a[1]; exit}' ;;
esac
