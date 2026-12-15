# Caelestia Rice

My personal Arch Linux desktop configuration and backup. This repository
collects my customised desktop setup, visual themes, and wallpaper automation
so the configuration can be restored or reviewed later.

## Components

### Desktop

- Hyprland
- Caelestia shell
- Personal Caelestia shell configuration

### GRUB

- Grub of Tsushima — White
- Personal modifications to the installed theme

### SDDM

- SilentSDDM
- Customised default configuration
- Login-screen tooltips disabled
- Custom visual settings and background media

### Wallpaper automation

- Bash wallpaper-rotation script
- Shuffle-bag randomisation to avoid repeats within a cycle
- Supports the image and video formats handled by the script
- Random rotation interval: 300–600 seconds (5–10 minutes)
- systemd user-service integration

## Repository layout

```text
caelestia-rice/
├── config/
│   ├── hypr/
│   └── caelestia/
├── docs/
│   ├── installation.md
│   └── theme-credits.md
├── screenshots/
├── scripts/
├── systemd/
│   └── user/
├── themes/
│   ├── grub/
│   └── sddm/
├── .gitignore
└── README.md
```

## Documentation

- [Installation guide](docs/installation.md)
- [Theme credits and attribution](docs/theme-credits.md)

## Notes

This is a personal configuration backup, not an official upstream project.
The theme directories contain modifications to existing projects; their
upstream authors and licence notices remain the relevant source of attribution.
