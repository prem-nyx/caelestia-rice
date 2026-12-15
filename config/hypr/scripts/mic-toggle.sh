#!/usr/bin/bash
set -euo pipefail

SOURCE="@DEFAULT_AUDIO_SOURCE@"

# Toggle microphone mute through PipeWire.
wpctl set-mute "$SOURCE" toggle

# Read the actual resulting state.
STATE="$(wpctl get-volume "$SOURCE")"

if [[ "$STATE" == *"[MUTED]"* ]]; then
    notify-send -a "Hyprland" \
        "Microphone muted" \
        "Microphone input is disabled."
else
    notify-send -a "Hyprland" \
        "Microphone enabled" \
        "Microphone input is active."
fi
