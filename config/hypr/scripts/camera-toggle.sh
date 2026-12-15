#!/usr/bin/bash
set -euo pipefail

HELPER="/usr/local/sbin/asus-camera-toggle"

# Execute the restricted root helper without prompting.
if ! STATE="$(sudo -n "$HELPER" 2>&1)"; then
    notify-send -a "Hyprland" -u critical \
        "Camera toggle failed" "$STATE"
    exit 1
fi

case "$STATE" in
    disabled)
        notify-send -a "Hyprland" \
            "Camera disabled" \
            "Webcam disconnected from Linux."
        ;;

    enabled)
        notify-send -a "Hyprland" \
            "Camera enabled" \
            "Webcam reconnected successfully."
        ;;

    *)
        notify-send -a "Hyprland" -u critical \
            "Unexpected camera state" "$STATE"
        exit 1
        ;;
esac
