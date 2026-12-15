#!/usr/bin/env bash
# Change the active GRUB theme background and/or SilentSDDM background.
# GRUB supports still images only. SilentSDDM supports images and videos.

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_VERSION='1.0.0'
TIMESTAMP="$(date +'%Y%m%d-%H%M%S')"
SYSTEM_BACKUP_ROOT="/var/backups/caelestia-rice/backgrounds/$TIMESTAMP"
DEFAULT_GRUB_THEME='/boot/grub/themes/grub-of-tsushima-white/theme.txt'
SDDM_THEME_DIR='/usr/share/sddm/themes/silent'

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Caelestia Rice background selector

Run:
  bash scripts/set-caelestia-rice-backgrounds.sh

The interactive menu can update GRUB, SilentSDDM, or both.
GRUB accepts PNG, JPG/JPEG, and TGA still images only.
SilentSDDM accepts JPG/JPEG/PNG images and AVI/MP4/MOV/MKV/M4V/WEBM videos.
GIF files are deliberately not accepted by SilentSDDM because they can crash SDDM.

The script backs up the active theme/config files before changing them. It does
not restart SDDM. GRUB configuration is regenerated only after confirmation.
EOF
}

confirm() {
  local prompt="$1" default="${2:-Y}" answer suffix
  if [[ "$default" == 'Y' ]]; then suffix='[Y/n]'; else suffix='[y/N]'; fi
  while true; do
    read -r -p "$prompt $suffix " answer || return 1
    answer="${answer,,}"
    if [[ -z "$answer" ]]; then [[ "$default" == 'Y' ]] && return 0 || return 1; fi
    case "$answer" in
      y|yes) return 0 ;;
      n|no) return 1 ;;
      *) printf 'Please answer y or n.\n' ;;
    esac
  done
}

expand_path() {
  local path="$1"
  case "$path" in
    '~') printf '%s\n' "$HOME" ;;
    '~/'*) printf '%s/%s\n' "$HOME" "${path#~/}" ;;
    *) printf '%s\n' "$path" ;;
  esac
}

read_existing_file() {
  local prompt="$1" input resolved
  while true; do
    read -r -e -p "$prompt" input || die 'Input cancelled.'
    [[ -n "$input" ]] || { printf 'A file path is required.\n'; continue; }
    resolved="$(expand_path "$input")"
    if [[ -f "$resolved" && -r "$resolved" ]]; then
      realpath -e -- "$resolved"
      return 0
    fi
    printf 'File not found or not readable: %s\n' "$resolved"
  done
}

backup_system_file() {
  local source="$1" relative="$2" destination
  sudo test -f "$source" || die "Cannot back up missing system file: $source"
  destination="$SYSTEM_BACKUP_ROOT/$relative"
  sudo install -d -m 700 "$(dirname -- "$destination")"
  sudo cp -a -- "$source" "$destination"
  log "Backup created: $destination"
}

backup_system_directory() {
  local source="$1" relative="$2" destination
  sudo test -d "$source" || return 0
  destination="$SYSTEM_BACKUP_ROOT/$relative"
  sudo install -d -m 700 "$(dirname -- "$destination")"
  sudo cp -a -- "$source" "$destination"
  log "Directory backup created: $destination"
}

get_grub_theme_file() {
  local configured=''
  if [[ -r /etc/default/grub ]]; then
    configured="$(python3 - /etc/default/grub <<'PY'
from pathlib import Path
import re
import sys

text = Path(sys.argv[1]).read_text()
values = re.findall(r'^\s*GRUB_THEME\s*=\s*(.*?)\s*$', text, flags=re.M)
if values:
    value = values[-1].strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
        value = value[1:-1]
    print(value)
PY
)"
  fi

  if [[ -n "$configured" && -f "$configured" ]]; then
    printf '%s\n' "$configured"
  elif [[ -f "$DEFAULT_GRUB_THEME" ]]; then
    printf '%s\n' "$DEFAULT_GRUB_THEME"
  else
    die 'Could not find the active GRUB theme. Set GRUB_THEME in /etc/default/grub or install Grub of Tsushima White first.'
  fi
}

set_grub_theme_background() {
  local source="$1" theme_file="$2" extension asset_name theme_dir grub_defaults grub_config
  extension="${source##*.}"
  extension="${extension,,}"
  case "$extension" in
    png|jpg|jpeg|tga) ;;
    *) die "GRUB does not support .$extension here. Choose a PNG, JPG/JPEG, or TGA image." ;;
  esac

  theme_dir="$(dirname -- "$theme_file")"
  sudo test -f "$theme_file" || die "GRUB theme file not found: $theme_file"
  asset_name="caelestia-background-$TIMESTAMP.$extension"
  backup_system_directory "$theme_dir" "grub/$(basename -- "$theme_dir")"

  sudo install -m 644 -- "$source" "$theme_dir/$asset_name"
  sudo python3 - "$theme_file" "$asset_name" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
asset = sys.argv[2]
text = path.read_text()
line = f'desktop-image: "{asset}"'
pattern = re.compile(r'^\s*desktop-image\s*:.*$', re.M)
if pattern.search(text):
    text = pattern.sub(line, text, count=1)
else:
    text = line + '\n' + text
path.write_text(text)
PY
  ok "GRUB theme background set to $asset_name"

  grub_defaults='/etc/default/grub'
  grub_config='/boot/grub/grub.cfg'
  [[ -f "$grub_defaults" ]] || die '/etc/default/grub is missing.'
  command -v grub-mkconfig >/dev/null 2>&1 || die 'grub-mkconfig is not installed. Install GRUB before applying this background.'

  local configured_theme grub_defaults_modified=0
  configured_theme="$(python3 - "$grub_defaults" <<'PY'
from pathlib import Path
import re
import sys
text = Path(sys.argv[1]).read_text()
values = re.findall(r'^\s*GRUB_THEME\s*=\s*(.*?)\s*$', text, flags=re.M)
if values:
    value = values[-1].strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
        value = value[1:-1]
    print(value)
PY
)"

  if [[ "$configured_theme" != "$theme_file" ]]; then
    if confirm "Set GRUB_THEME to $theme_file in /etc/default/grub?" 'Y'; then
      backup_system_file "$grub_defaults" 'etc/default/grub'
      sudo python3 - "$grub_defaults" "$theme_file" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
value = sys.argv[2]
text = path.read_text()
new_line = f'GRUB_THEME="{value}"'
pattern = re.compile(r'^\s*#?\s*GRUB_THEME\s*=.*$', re.M)
if pattern.search(text):
    text = pattern.sub(new_line, text, count=1)
else:
    text = text.rstrip() + '\n' + new_line + '\n'
path.write_text(text)
PY
      grub_defaults_modified=1
    else
      warn 'The image was copied into the theme, but this theme is not selected by /etc/default/grub. It may not appear at boot.'
      return 0
    fi
  fi

  if ! confirm 'Regenerate /boot/grub/grub.cfg now?' 'Y'; then
    warn 'GRUB configuration was not regenerated. Run: sudo grub-mkconfig -o /boot/grub/grub.cfg'
    return 0
  fi

  local temporary_output
  sudo install -d -m 755 /boot/grub
  temporary_output="$(sudo mktemp /boot/grub/grub.cfg.caelestia-rice.XXXXXX)"
  if sudo grub-mkconfig -o "$temporary_output" && sudo test -s "$temporary_output"; then
    if sudo test -f "$grub_config"; then backup_system_file "$grub_config" 'boot/grub/grub.cfg'; fi
    if sudo install -m 600 "$temporary_output" "$grub_config"; then
      sudo rm -f -- "$temporary_output"
      ok 'GRUB configuration regenerated successfully.'
    else
      sudo rm -f -- "$temporary_output"
      warn 'Could not install the generated grub.cfg. The original grub.cfg should remain in place.'
      if (( grub_defaults_modified == 1 )); then
        sudo cp -a -- "$SYSTEM_BACKUP_ROOT/etc/default/grub" "$grub_defaults"
      fi
      die 'GRUB configuration was not updated.'
    fi
  else
    sudo rm -f -- "$temporary_output"
    warn 'grub-mkconfig failed. The previous grub.cfg was left untouched.'
    if (( grub_defaults_modified == 1 )); then
      sudo cp -a -- "$SYSTEM_BACKUP_ROOT/etc/default/grub" "$grub_defaults"
    fi
    die 'Inspect the GRUB generation messages above.'
  fi
}

get_sddm_active_config() {
  local metadata="$SDDM_THEME_DIR/metadata.desktop" config_relative
  sudo test -f "$metadata" || die "SilentSDDM was not found at $SDDM_THEME_DIR. Install it first."
  config_relative="$(sudo awk -F= '/^[[:space:]]*ConfigFile[[:space:]]*=/ {sub(/^[^=]*=/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print; exit}' "$metadata")"
  [[ -n "$config_relative" ]] || die 'ConfigFile= was not found in SilentSDDM metadata.desktop.'
  [[ "$config_relative" != /* && "$config_relative" != *'..'* ]] || die "Unsafe ConfigFile path in metadata.desktop: $config_relative"
  printf '%s\n' "$SDDM_THEME_DIR/$config_relative"
}

check_sddm_version() {
  local version
  version="$(pacman -Q sddm 2>/dev/null | awk '{print $2}' | cut -d- -f1 || true)"
  [[ -n "$version" ]] || die 'SDDM is not installed (or its package version cannot be read).'
  if [[ "$(printf '%s\n' '0.21.0' "$version" | sort -V | head -n1)" != '0.21.0' ]]; then
    die "SilentSDDM requires SDDM 0.21.0 or newer; detected $version."
  fi
}

set_sddm_background() {
  local source="$1" mode="$2" extension supported config_file asset_name background_dir
  check_sddm_version
  extension="${source##*.}"
  extension="${extension,,}"

  case "$mode:$extension" in
    image:jpg|image:jpeg|image:png) supported=1 ;;
    video:avi|video:mp4|video:mov|video:mkv|video:m4v|video:webm) supported=1 ;;
    *) supported=0 ;;
  esac
  (( supported == 1 )) || die "The selected .$extension file is not a supported SilentSDDM $mode format. GIF is not supported."

  if [[ "$mode" == 'video' ]] && { ! pacman -Q qt6-multimedia >/dev/null 2>&1 || ! pacman -Q qt6-multimedia-ffmpeg >/dev/null 2>&1; }; then
    warn 'SilentSDDM video playback requires qt6-multimedia and its FFmpeg backend on Arch.'
    confirm 'Install qt6-multimedia and qt6-multimedia-ffmpeg now (with a full pacman upgrade)?' 'Y' || die 'Video support dependencies were not installed.'
    sudo pacman -Syu --needed qt6-multimedia qt6-multimedia-ffmpeg
    pacman -Q qt6-multimedia >/dev/null 2>&1 && pacman -Q qt6-multimedia-ffmpeg >/dev/null 2>&1 || die 'SilentSDDM video support dependencies are still unavailable.'
  fi

  config_file="$(get_sddm_active_config)"
  sudo test -f "$config_file" || die "Active SilentSDDM preset not found: $config_file"
  background_dir="$SDDM_THEME_DIR/backgrounds"
  sudo install -d -m 755 "$background_dir"
  asset_name="caelestia-background-$TIMESTAMP.$extension"

  backup_system_file "$config_file" "sddm/$(basename -- "$config_file")"
  sudo install -m 644 -- "$source" "$background_dir/$asset_name"
  if ! sudo python3 - "$config_file" "$asset_name" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
background = sys.argv[2]
changes = {
    'background': f'\"{background}\"',
    'use-background-color': 'false',
}
lines = path.read_text().splitlines()


def update_section(source_lines, section_name):
    header = re.compile(r'^\s*\[' + re.escape(section_name) + r'\]\s*$')
    section_start = next((i for i, line in enumerate(source_lines) if header.match(line)), None)
    if section_start is None:
        if source_lines and source_lines[-1].strip():
            source_lines.append('')
        source_lines.append(f'[{section_name}]')
        section_start = len(source_lines) - 1

    section_end = len(source_lines)
    for i in range(section_start + 1, len(source_lines)):
        if re.match(r'^\s*\[[^]]+\]\s*$', source_lines[i]):
            section_end = i
            break

    segment = source_lines[section_start + 1:section_end]
    for key, value in changes.items():
        key_pattern = re.compile(r'^\s*' + re.escape(key) + r'\s*=')
        matches = [i for i, line in enumerate(segment) if key_pattern.match(line)]
        replacement = f'{key} = {value}'
        if matches:
            first = matches[0]
            indent = re.match(r'^\s*', segment[first]).group(0)
            segment[first] = indent + replacement
            # Remove duplicate active assignments for the same key in this section.
            for index in reversed(matches[1:]):
                del segment[index]
        else:
            segment.append(replacement)

    source_lines[section_start + 1:section_end] = segment


update_section(lines, 'LoginScreen')
update_section(lines, 'LockScreen')
path.write_text('\n'.join(lines).rstrip() + '\n')
PY
  then
    sudo rm -f -- "$background_dir/$asset_name"
    sudo cp -a -- "$SYSTEM_BACKUP_ROOT/sddm/$(basename -- "$config_file")" "$config_file"
    die 'Could not update the active SilentSDDM preset. The original preset was restored from backup.'
  fi

  ok "SilentSDDM $mode background set to $asset_name"
  log "Updated both LoginScreen and LockScreen in $(basename -- "$config_file")."
  warn 'The SDDM service was not restarted. The new background will be used by the next greeter session.'
}

main() {
  local selection grub_file sddm_file sddm_mode mode_choice
  if (($#)); then
    case "$1" in
      -h|--help) usage; return 0 ;;
      *) die "Unknown option: $1 (use --help)." ;;
    esac
  fi
  printf '\n\033[1;35mCaelestia Rice background selector v%s\033[0m\n\n' "$SCRIPT_VERSION"

  [[ "$EUID" -ne 0 ]] || die 'Do not run this script with sudo. Run it as your normal user.'
  command -v sudo >/dev/null 2>&1 || die 'sudo is required.'
  command -v python3 >/dev/null 2>&1 || die 'python3 is required.'
  command -v realpath >/dev/null 2>&1 || die 'realpath is required.'
  command -v pacman >/dev/null 2>&1 || die 'This script currently targets Arch Linux.'
  sudo -v

  cat <<'EOF'
What would you like to change?
  1) GRUB and SilentSDDM
  2) GRUB only
  3) SilentSDDM only
EOF
  read -r -p 'Choose [1-3]: ' selection
  case "$selection" in
    1|2|3) ;;
    *) die 'Invalid selection.' ;;
  esac

  if [[ "$selection" == '1' || "$selection" == '2' ]]; then
    printf '\nGRUB supports static images only (PNG, JPG/JPEG, TGA).\n'
    grub_file="$(read_existing_file 'Path to the GRUB background image: ')"
    local active_theme
    active_theme="$(get_grub_theme_file)"
    set_grub_theme_background "$grub_file" "$active_theme"
  fi

  if [[ "$selection" == '1' || "$selection" == '3' ]]; then
    printf '\nSilentSDDM background type:\n  1) Image (JPG/JPEG/PNG)\n  2) Video (AVI/MP4/MOV/MKV/M4V/WEBM)\n'
    read -r -p 'Choose [1-2]: ' mode_choice
    case "$mode_choice" in
      1) sddm_mode='image' ;;
      2) sddm_mode='video' ;;
      *) die 'Invalid SilentSDDM background type.' ;;
    esac
    sddm_file="$(read_existing_file "Path to the SilentSDDM $sddm_mode file: ")"
    set_sddm_background "$sddm_file" "$sddm_mode"
  fi

  printf '\n\033[1;32mRequested background changes completed.\033[0m\n'
  printf 'System backups: %s\n' "$SYSTEM_BACKUP_ROOT"
  printf 'GRUB uses a still image; video is supported only by SilentSDDM.\n'
}

main "$@"
