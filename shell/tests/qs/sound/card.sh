#!/usr/bin/env bash
# Stands in for pw-dump: a laptop sound card whose earphone jack is in while the file `jack` exists.
say() {
  cat <<J
[
  { "id": 49, "info": { "props": { "media.class": "Audio/Device", "device.name": "alsa_card.pci-0" }, "params": {
    "EnumRoute": [ { "index": 2, "direction": "Output", "description": "Speaker", "available": "unknown", "info": [ 1, "port.type", "speaker" ] },
                   { "index": 3, "direction": "Output", "description": "Headphones", "available": "$1", "info": [ 1, "port.type", "headphones" ] } ],
    "Route": [ { "index": $2, "direction": "Output" } ] } } }
]
J
}
if [ -e "$OS_RISE_TMP/jack" ]; then say yes 3; else say no 2; fi
[ "${1:-}" = -m ] || exit 0
until [ -e "$OS_RISE_TMP/jack" ]; do sleep .1; done; say yes 3
while [ -e "$OS_RISE_TMP/jack" ]; do sleep .1; done; say no 2
sleep 60
