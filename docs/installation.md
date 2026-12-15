# Installation Guide

These instructions describe restoring this configuration on an Arch Linux
system. Paths and package availability can differ between installations.
Review the commands and back up existing files before replacing anything.
Run commands from the root of this repository unless otherwise specified.

## 1. Caelestia shell configuration

Back up the current file if it exists, then install the repository copy:

```bash
mkdir -p "$HOME/.config/caelestia"

if [[ -f "$HOME/.config/caelestia/shell.json" ]]; then
    cp -a "$HOME/.config/caelestia/shell.json" \
        "$HOME/.config/caelestia/shell.json.backup.$(date +%Y%m%d-%H%M%S)"
fi

install -Dm644 config/caelestia/shell.json \
    "$HOME/.config/caelestia/shell.json"
```

## 2. Wallpaper rotation script and systemd user service

Install the executable script and the user service unit:

```bash
install -Dm755 scripts/caelestia-wallpaper-rotation \
    "$HOME/.local/bin/caelestia-wallpaper-rotation"

install -Dm644 systemd/user/caelestia-wallpaper-rotation.service \
    "$HOME/.config/systemd/user/caelestia-wallpaper-rotation.service"

systemctl --user daemon-reload
```

Start the service for the current session:

```bash
systemctl --user start caelestia-wallpaper-rotation.service
```

Enable it at login only if automatic startup is desired:

```bash
systemctl --user enable caelestia-wallpaper-rotation.service
```

The service defaults to `~/Pictures/Wallpapers` and a random interval between
300 and 600 seconds. The wallpaper directory and interval can be changed in
the service unit's environment settings.

Useful checks:

```bash
systemctl --user status caelestia-wallpaper-rotation.service
journalctl --user -u caelestia-wallpaper-rotation.service -f
```

## 3. GRUB theme

Copy the theme directory into the GRUB themes directory:

```bash
sudo install -d /boot/grub/themes
sudo cp -a themes/grub/grub-of-tsushima-white \
    /boot/grub/themes/
```

Back up and edit `/etc/default/grub`. Set the theme path to:

```ini
GRUB_THEME="/boot/grub/themes/grub-of-tsushima-white/theme.txt"
```

Then regenerate the GRUB configuration on a typical Arch GRUB installation:

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

Check your bootloader installation and configuration path before regenerating.
Do not assume that every EFI or multi-boot installation uses the same layout.

## 4. SDDM theme

Copy the theme directory:

```bash
sudo install -d /usr/share/sddm/themes
sudo cp -a themes/sddm/silent /usr/share/sddm/themes/
```

Set the effective SDDM theme to `silent` in the active SDDM configuration:

```ini
[Theme]
Current=silent
```

Check both `/etc/sddm.conf` and `/etc/sddm.conf.d/` for conflicting settings.
The effective configuration depends on the files and precedence on the target
system; avoid leaving multiple conflicting theme selections.

The copied theme selects its preset through the `ConfigFile` entry in
`/usr/share/sddm/themes/silent/metadata.desktop`. This backup uses
`configs/default.conf`. The default preset has login-screen tooltips disabled.

Reboot to test the greeter. Avoid restarting SDDM from an active graphical
session unless you are prepared for the graphical session to terminate.

## 5. General restore notes

- Back up existing configuration files before replacing them.
- Confirm that Caelestia, GRUB, SDDM, and their dependencies are installed.
- Confirm that the required wallpaper and background media files are present.
- Check file ownership and permissions after restoring system-level themes.
- Retain the theme licence and attribution files included in this repository.
- Review system-specific paths before applying any command.

## Hyprland configuration

The repository stores the personal Hyprland configuration under `config/hypr/`.
Review its monitor, input, environment, startup-command, and keybinding settings
before restoring them on another machine. Some values may be specific to the
original hardware or installed applications.

Back up the existing configuration, then merge the repository files:

```bash
if [[ -d "$HOME/.config/hypr" ]]; then
    cp -a "$HOME/.config/hypr" \
        "$HOME/.config/hypr.backup.$(date +%Y%m%d-%H%M%S)"
fi
mkdir -p "$HOME/.config/hypr"
cp -a config/hypr/. "$HOME/.config/hypr/"
```

## Additional Caelestia user configuration

The repository also stores `hypr-user.lua`, `hypr-vars.lua`, `user-config.fish`,
and monitor-specific shell configuration under `config/caelestia/`.
Review monitor-specific files (for example, `monitors/eDP-1/`) before restoring
them on different hardware. Back up the existing directory before merging:

```bash
if [[ -d "$HOME/.config/caelestia" ]]; then
    cp -a "$HOME/.config/caelestia" \
        "$HOME/.config/caelestia.backup.$(date +%Y%m%d-%H%M%S)"
fi
mkdir -p "$HOME/.config/caelestia"
cp -a config/caelestia/. "$HOME/.config/caelestia/"
```
