# fedora-hyprland-setup

My Fedora + Hyprland (ML4W) setup on an ASUS Vivobook 16 (Intel + RTX 4050),
saved so I can wipe the machine and get it back exactly as it was.

**Coming back to Fedora? Read [RESTORE.md](RESTORE.md).**

## What's here

| Path | What |
|---|---|
| `snapshot/dotfiles/` | Every config: Hyprland, hyprlock, ML4W tree (Waybar, Rofi, Kitty, SwayNC, Quickshell, wlogout, matugen, shells), KDE/Plasma settings, `~/.bashrc` etc., own scripts, `.desktop` files, VS Code + mpv settings, current wallpaper |
| `snapshot/packages/` | 473 dnf packages, COPRs, repo files, Flatpaks, pipx/cargo/npm tools, VS Code extensions, theme/icon names |
| `snapshot/system/` | `/etc` tweaks (ASUS supergfxd/asusd, dnf.conf, sysctl, keyboard), kernel args, enabled services, groups |
| `snapshot/desktop/` | GTK/GNOME dconf settings (dark mode, cursor, fonts) |
| `snapshot/SNAPSHOT_INFO.md` | Fedora/kernel/Hyprland versions at snapshot time |
| `scripts/backup-configs.sh` | Refreshes `snapshot/` from the live system |
| `scripts/restore.sh` | Rebuilds everything on a fresh install (`--dry-run` first) |
| `scripts/secret-scan.sh` | Checks for tokens/keys before pushing (this repo is public) |
| `hypr/`, `fastfetch/`, `docs/` | Notes and docs |

## Keep it up to date

```bash
cd ~/fedora-hyprland-setup
./scripts/backup-configs.sh
./scripts/secret-scan.sh        # must say "clean" (or only known false positives)
git add -A && git commit -m "Update snapshot" && git push
```

## What is deliberately NOT in this repo

This repo is public, so configs are copied from an allowlist only. Never saved:
browser profiles, `gh`/Codex/Claude tokens, KDE Wallet, KDE Connect, mail
accounts, shell history, SSH/GPG keys, Wi-Fi passwords, Steam games.
The full `~/Pictures/wallpapers` collection (1.9 GB) is too big for git and
lives in the separate Google Drive / USB backup.
