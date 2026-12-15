
#!/usr/bin/env fish

# ==========================================
# TV MODE - Hyprland + PipeWire + AWWW
# ==========================================

set -l CARD "alsa_card.pci-0000_00_1f.3"

set -l HDMI_PROFILE "output:hdmi-stereo"
set -l ANALOG_PROFILE "output:analog-stereo+input:analog-stereo"

set -l WALLPAPER "$HOME/Pictures/Wallpapers/samurai.jpg"

# Find a sink by its name suffix, waiting for PipeWire.
function wait_for_sink --argument-names suffix
    for attempt in (seq 1 20)
        set -l sink (pactl list short sinks | awk -v suffix="$suffix" 'index($2, suffix) {print $2; exit}')

        if test -n "$sink"
            echo "$sink"
            return 0
        end

        sleep 0.25
    end

    return 1
end

# Move existing audio streams as well as future ones.
function move_audio_streams --argument-names sink
    pactl set-default-sink "$sink"

    for input_id in (pactl list short sink-inputs | awk '{print $1}')
        pactl move-sink-input "$input_id" "$sink" 2>/dev/null
    end
end

# Wait for AWWW to be ready.
function wait_for_awww
    for attempt in (seq 1 20)
        if awww query >/dev/null 2>&1
            return 0
        end

        sleep 0.25
    end

    return 1
end

# Is the TV currently connected?
if hyprctl monitors | grep -q '^Monitor HDMI-A-1'
    echo "[TV MODE] TV detected. Enabling TV configuration..."

    # Switch audio hardware profile to HDMI.
    pactl set-card-profile "$CARD" "$HDMI_PROFILE"

    set -l sink (wait_for_sink '.hdmi-stereo')

    if test -n "$sink"
        move_audio_streams "$sink"
        echo "[TV MODE] Audio routed to HDMI."
    else
        echo "[TV MODE] ERROR: HDMI audio sink was not found."
    end

    # Restore the TV wallpaper.
    if wait_for_awww
        if not awww restore --outputs HDMI-A-1
            awww img --outputs HDMI-A-1 "$WALLPAPER" --transition-type fade
        end
    end

    echo "[TV MODE] TV configuration complete."

else
    echo "[TV MODE] TV disconnected. Restoring laptop configuration..."

    # Switch the audio card back to its built-in speakers.
    pactl set-card-profile "$CARD" "$ANALOG_PROFILE"

    set -l sink (wait_for_sink '.analog-stereo')

    if test -n "$sink"
        move_audio_streams "$sink"
        echo "[TV MODE] Audio routed to laptop speakers."
    else
        echo "[TV MODE] ERROR: Analog audio sink was not found."
    end

    # Restore the laptop's own wallpaper cache.
    if wait_for_awww
        awww restore --outputs eDP-1
    end

    echo "[TV MODE] Laptop configuration restored."
end
