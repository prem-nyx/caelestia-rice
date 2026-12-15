#!/usr/bin/env bash
# Install the Caelestia Rice dotfiles on Arch Linux.
# Run as a regular user: bash scripts/install-caelestia-rice.sh

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_VERSION='1.0.0'
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
TIMESTAMP="$(date +'%Y%m%d-%H%M%S')"
USER_BACKUP_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia-rice/backups/$TIMESTAMP"
SYSTEM_BACKUP_ROOT="/var/backups/caelestia-rice/$TIMESTAMP"

# Official repository packages. The stable Caelestia shell is installed separately
# from the AUR because it is not an official Arch package.
OFFICIAL_GROUPS=(
  base-devel
)

OFFICIAL_PACKAGES=(
  aubio
  brightnessctl
  cliphist
  dart-sass
  ddcutil
  ffmpeg
  fuzzel
  glib2
  gpu-screen-recorder
  libnotify
  libpipewire
  libqalculate
  lm_sensors
  matugen
  power-profiles-daemon
  swappy
  ttf-cascadia-code-nerd
  ttf-material-symbols-variable
  cava
  fish
  fontconfig
  git
  gnome-keyring
  grim
  grub
  hyprland
  jq
  networkmanager
  pipewire
  pipewire-pulse
  playerctl
  python
  qt5-wayland
  qt6-base
  qt6-declarative
  qt6-imageformats
  qt6-multimedia
  qt6-multimedia-ffmpeg
  qt6-svg
  qt6-virtualkeyboard
  qt6-wayland
  rsync
  sddm
  slurp
  wl-clipboard
  wireplumber
  xdg-desktop-portal-hyprland
  xorg-xwayland
)

SKIP_PACKAGES=0
SKIP_SYSTEM_THEMES=0
SKIP_USER_SERVICE=0

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ OK ]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Caelestia Rice installer

Usage:
  bash scripts/install-caelestia-rice.sh [options]

Options:
  --skip-packages       Do not install system/AUR packages.
  --skip-system-themes  Do not install GRUB or SilentSDDM theme files.
  --skip-user-service   Do not install the wallpaper rotation script/service.
  -h, --help            Show this help.

The installer must be run as a regular user on Arch Linux. Package installation
performs a full system upgrade with pacman -Syu and may build AUR packages; review
all prompts. It backs up existing configs before copying files. It does not run
grub-install, enable/restart SDDM, or replace your display manager.
EOF
}

while (($#)); do
  case "$1" in
    --skip-packages) SKIP_PACKAGES=1 ;;
    --skip-system-themes) SKIP_SYSTEM_THEMES=1 ;;
    --skip-user-service) SKIP_USER_SERVICE=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown option: $1 (use --help)." ;;
  esac
  shift
done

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

require_file() {
  [[ -f "$1" ]] || die "Required repository file is missing: $1"
}

backup_user_path() {
  local source="$1" relative="$2" destination
  [[ -e "$source" || -L "$source" ]] || return 0
  destination="$USER_BACKUP_ROOT/$relative"
  mkdir -p -- "$(dirname -- "$destination")"
  cp -a -- "$source" "$destination"
  log "Backed up $source -> $destination"
}

backup_system_path() {
  local source="$1" relative="$2" destination
  sudo test -e "$source" || sudo test -L "$source" || return 0
  destination="$SYSTEM_BACKUP_ROOT/$relative"
  sudo install -d -m 700 "$SYSTEM_BACKUP_ROOT/$(dirname -- "$relative")"
  sudo cp -a -- "$source" "$destination"
  log "System backup created: $destination"
}

copy_user_tree() {
  local source="$1" destination="$2" label="$3"
  [[ -d "$source" ]] || die "Missing $label source directory: $source"
  if [[ -e "$destination" || -L "$destination" ]]; then
    backup_user_path "$destination" "user-config/$(basename -- "$destination")"
  fi
  mkdir -p -- "$destination"
  rsync -a -- "$source/" "$destination/"
  ok "$label copied to $destination"
}

copy_system_tree() {
  local source="$1" destination="$2" relative="$3" label="$4"
  [[ -d "$source" ]] || die "Missing $label source directory: $source"
  backup_system_path "$destination" "$relative"
  sudo install -d -m 755 "$destination"
  sudo rsync -a -- "$source/" "$destination/"
  ok "$label copied to $destination"
}

install_aur_helper() {
  local temporary_directory
  if command -v paru >/dev/null 2>&1; then
    AUR_HELPER='paru'
    return 0
  elif command -v yay >/dev/null 2>&1; then
    AUR_HELPER='yay'
    return 0
  fi

  warn 'Neither paru nor yay is installed; Caelestia Shell and its CLI are distributed through the AUR.'
  command -v makepkg >/dev/null 2>&1 || die 'makepkg was not found. Install the base-devel group, then rerun this script.'
  confirm 'Build and install paru from the Arch User Repository now?' 'N' || \
    die 'An AUR helper is required to install caelestia-shell and caelestia-cli. Install paru or yay, then rerun this script.'

  temporary_directory="$(mktemp -d -t caelestia-rice-paru.XXXXXX)"
  log 'Cloning the paru PKGBUILD from the AUR. Review the build prompts before accepting.'
  if ! git clone https://aur.archlinux.org/paru.git "$temporary_directory/paru"; then
    rm -rf -- "$temporary_directory"
    die 'Could not clone the paru AUR repository.'
  fi
  if ! (cd "$temporary_directory/paru" && makepkg -si); then
    rm -rf -- "$temporary_directory"
    die 'paru installation failed or was cancelled.'
  fi
  rm -rf -- "$temporary_directory"
  command -v paru >/dev/null 2>&1 || die 'paru was not found after installation.'
  AUR_HELPER='paru'
}

install_packages() {
  local package
  log 'Refreshing package databases and performing a full Arch upgrade while installing dependencies.'
  log 'This uses pacman -Syu to avoid an unsupported partial upgrade.'
  sudo pacman -Syu --needed "${OFFICIAL_GROUPS[@]}" "${OFFICIAL_PACKAGES[@]}"

  for package in "${OFFICIAL_PACKAGES[@]}"; do
    pacman -Qq "$package" >/dev/null 2>&1 || die "Package installation did not complete: $package"
  done
  ok 'Official repository dependencies are installed.'

  install_aur_helper
  log 'Installing the stable Caelestia Shell and CLI packages from the AUR.'
  "$AUR_HELPER" -S --needed caelestia-shell caelestia-cli
  command -v caelestia >/dev/null 2>&1 || die 'The caelestia CLI was not found after installing caelestia-cli. Check the AUR package output.'
}

configure_grub_theme() {
  local defaults='/etc/default/grub'
  local theme_file='/boot/grub/themes/grub-of-tsushima-white/theme.txt'
  local grub_output='/boot/grub/grub.cfg'
  local temporary_output

  if [[ ! -f "$defaults" || ! -x "$(command -v grub-mkconfig || true)" ]]; then
    warn 'GRUB configuration file or grub-mkconfig is unavailable; the theme was copied but not activated.'
    return 0
  fi
  [[ -f "$theme_file" ]] || { warn "GRUB theme file not found at $theme_file; skipping activation."; return 0; }

  if ! confirm 'Set Grub of Tsushima White as the active GRUB theme and regenerate grub.cfg?' 'N'; then
    log 'Leaving the current GRUB configuration unchanged.'
    return 0
  fi

  backup_system_path "$defaults" 'etc/default/grub'
  sudo python3 - "$defaults" "$theme_file" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
value = sys.argv[2]
text = path.read_text()
new_line = f'GRUB_THEME="{value}"'
pattern = re.compile(r'^\s*#?\s*GRUB_THEME\s*=.*$', re.MULTILINE)
if pattern.search(text):
    text = pattern.sub(new_line, text, count=1)
else:
    text = text.rstrip() + '\n' + new_line + '\n'
path.write_text(text)
PY

  if sudo test -f "$grub_output"; then backup_system_path "$grub_output" 'boot/grub/grub.cfg'; fi
  temporary_output="$(sudo mktemp /boot/grub/grub.cfg.caelestia-rice.XXXXXX)"
  if sudo grub-mkconfig -o "$temporary_output" && sudo test -s "$temporary_output" && \
      sudo install -m 600 "$temporary_output" "$grub_output"; then
    sudo rm -f -- "$temporary_output"
    ok 'GRUB theme activated and grub.cfg regenerated.'
  else
    sudo rm -f -- "$temporary_output"
    warn 'GRUB configuration generation or installation failed. Restoring /etc/default/grub from the backup.'
    sudo cp -a -- "$SYSTEM_BACKUP_ROOT/etc/default/grub" "$defaults"
    if sudo test -f "$SYSTEM_BACKUP_ROOT/boot/grub/grub.cfg"; then
      sudo cp -a -- "$SYSTEM_BACKUP_ROOT/boot/grub/grub.cfg" "$grub_output"
    fi
    return 1
  fi
}

check_sddm_version() {
  local version
  version="$(pacman -Q sddm 2>/dev/null | awk '{print $2}' | cut -d- -f1 || true)"
  [[ -n "$version" ]] || { warn 'SDDM is not installed; skipping SDDM activation.'; return 1; }
  if [[ "$(printf '%s\n' '0.21.0' "$version" | sort -V | head -n1)" != '0.21.0' ]]; then
    warn "SilentSDDM requires SDDM 0.21.0 or newer (detected $version)."
    return 1
  fi
  return 0
}

configure_sddm_theme() {
  local config_file='/etc/sddm.conf'
  check_sddm_version || return 0
  if ! confirm 'Set SilentSDDM as the active SDDM theme in /etc/sddm.conf?' 'N'; then
    log 'SilentSDDM was installed but was not activated in SDDM.'
    return 0
  fi

  backup_system_path "$config_file" 'etc/sddm.conf'
  sudo python3 - "$config_file" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
changes_by_section = {
    'General': {
        'InputMethod': 'qtvirtualkeyboard',
        'GreeterEnvironment': 'QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard',
    },
    'Theme': {'Current': 'silent'},
}
lines = path.read_text().splitlines() if path.exists() else []


def update_section(source_lines, section_name, changes):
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
        replacement = f'{key}={value}'
        if matches:
            first = matches[0]
            indent = re.match(r'^\s*', segment[first]).group(0)
            segment[first] = indent + replacement
            for index in reversed(matches[1:]):
                del segment[index]
        else:
            segment.append(replacement)

    source_lines[section_start + 1:section_end] = segment


for section, changes in changes_by_section.items():
    update_section(lines, section, changes)
path.write_text('\n'.join(lines).rstrip() + '\n')
PY
  sudo chmod 644 "$config_file"
  ok 'SilentSDDM selected in /etc/sddm.conf.'
  warn 'SDDM was not enabled or restarted. Review the active display-manager setup before switching/rebooting.'
}

install_user_configs() {
  copy_user_tree "$REPO_ROOT/config/hypr" "$HOME/.config/hypr" 'Hyprland configuration'
  copy_user_tree "$REPO_ROOT/config/caelestia" "$HOME/.config/caelestia" 'Caelestia configuration'
}

install_user_service() {
  local service_source="$REPO_ROOT/systemd/user/caelestia-wallpaper-rotation.service"
  local script_source="$REPO_ROOT/scripts/caelestia-wallpaper-rotation"
  local service_destination="$HOME/.config/systemd/user/caelestia-wallpaper-rotation.service"
  local script_destination="$HOME/.local/bin/caelestia-wallpaper-rotation"

  require_file "$service_source"
  require_file "$script_source"

  if [[ -e "$script_destination" ]]; then backup_user_path "$script_destination" 'user-bin/caelestia-wallpaper-rotation'; fi
  if [[ -e "$service_destination" ]]; then backup_user_path "$service_destination" 'systemd-user/caelestia-wallpaper-rotation.service'; fi

  install -Dm755 "$script_source" "$script_destination"
  install -Dm644 "$service_source" "$service_destination"
  mkdir -p "$HOME/Pictures/Wallpapers"

  if ! command -v caelestia >/dev/null 2>&1; then
    warn 'The caelestia CLI is not available. The service was copied but will not be enabled until caelestia is installed and available in PATH.'
    return 0
  fi

  if command -v systemctl >/dev/null 2>&1 && systemctl --user daemon-reload; then
    ok 'Wallpaper rotation script and user service installed.'
    if confirm 'Enable and start automatic wallpaper rotation now?' 'Y'; then
      if systemctl --user enable --now caelestia-wallpaper-rotation.service; then
        ok 'Wallpaper rotation service enabled.'
      else
        warn 'Could not start the user service in this session. Run: systemctl --user enable --now caelestia-wallpaper-rotation.service'
      fi
    else
      log 'Service installed but left disabled.'
    fi
  else
    warn 'Could not contact the user systemd manager. The service is installed; run systemctl --user daemon-reload when logged into your desktop.'
  fi
}

main() {
  printf '\n\033[1;35mCaelestia Rice installer v%s\033[0m\n\n' "$SCRIPT_VERSION"

  [[ "$EUID" -ne 0 ]] || die 'Do not run this installer with sudo. Run it as your normal user; it will request sudo when needed.'
  [[ -f /etc/arch-release ]] || die 'This installer targets Arch Linux. It will not run on an unverified distribution.'
  command -v pacman >/dev/null 2>&1 || die 'pacman was not found.'
  command -v sudo >/dev/null 2>&1 || die 'sudo is required.'
  command -v rsync >/dev/null 2>&1 || log 'rsync will be installed with the dependency set.'

  require_file "$REPO_ROOT/README.md"
  require_file "$REPO_ROOT/config/hypr/hyprland.lua"
  require_file "$REPO_ROOT/config/caelestia/shell.json"
  require_file "$REPO_ROOT/themes/grub/grub-of-tsushima-white/theme.txt"
  require_file "$REPO_ROOT/themes/sddm/silent/metadata.desktop"

  log "Repository: $REPO_ROOT"
  log "User: $USER"
  log "User backup location: $USER_BACKUP_ROOT"
  log "System backup location: $SYSTEM_BACKUP_ROOT"

  confirm 'Continue with Arch dependency installation and dotfile deployment?' 'Y' || die 'Installation cancelled.'
  sudo -v

  if (( SKIP_PACKAGES == 0 )); then
    install_packages
  else
    warn 'Package installation skipped by request. Required commands/packages must already be present.'
    command -v rsync >/dev/null 2>&1 || die 'rsync is required when --skip-packages is used.'
    command -v python3 >/dev/null 2>&1 || die 'python3 is required when --skip-packages is used.'
  fi

  mkdir -p "$USER_BACKUP_ROOT"
  install_user_configs

  if (( SKIP_USER_SERVICE == 0 )); then
    install_user_service
  else
    log 'Wallpaper service installation skipped by request.'
  fi

  if (( SKIP_SYSTEM_THEMES == 0 )); then
    copy_system_tree "$REPO_ROOT/themes/grub/grub-of-tsushima-white" \
      '/boot/grub/themes/grub-of-tsushima-white' \
      'boot/grub/themes/grub-of-tsushima-white' 'Grub of Tsushima White theme'

    copy_system_tree "$REPO_ROOT/themes/sddm/silent" \
      '/usr/share/sddm/themes/silent' \
      'usr/share/sddm/themes/silent' 'SilentSDDM theme'

    if [[ -d "$REPO_ROOT/themes/sddm/silent/fonts" ]]; then
      backup_system_path '/usr/local/share/fonts/silent-sddm' 'usr/local/share/fonts/silent-sddm'
      sudo install -d -m 755 /usr/local/share/fonts/silent-sddm
      sudo rsync -a -- "$REPO_ROOT/themes/sddm/silent/fonts/" /usr/local/share/fonts/silent-sddm/
      if command -v fc-cache >/dev/null 2>&1; then fc-cache -f /usr/local/share/fonts/silent-sddm || warn 'Font cache refresh failed.'; fi
      ok 'SilentSDDM fonts installed.'
    fi

    configure_grub_theme || warn 'GRUB activation encountered an error; inspect /etc/default/grub and the backup before rebooting.'
    configure_sddm_theme
  else
    log 'System theme installation skipped by request.'
  fi

  printf '\n\033[1;32mInstallation steps completed.\033[0m\n'
  printf 'User backups:   %s\n' "$USER_BACKUP_ROOT"
  printf 'System backups: %s\n' "$SYSTEM_BACKUP_ROOT"
  printf '\nImportant follow-up checks:\n'
  printf '  1. Review ~/.config/hypr and ~/.config/caelestia for hardware-specific settings (especially the eDP-1 monitor entry).\n'
  printf '  2. Confirm your display manager and bootloader are configured as intended. This script does not enable/restart SDDM or install GRUB to a disk.\n'
  printf '  3. Log out/in or reboot only after verifying the new configuration.\n'
}

main "$@"
