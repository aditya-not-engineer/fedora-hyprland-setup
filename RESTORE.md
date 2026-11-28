# Restoring my Fedora + Hyprland setup

For: ASUS Vivobook 16 V3607VU (Intel iGPU + RTX 4050), coming back from Windows.
Snapshot taken 2026-11-29 on Fedora 44, Hyprland 0.57.2 (see `snapshot/SNAPSHOT_INFO.md`).

## 1. Install Fedora

1. Download Fedora (KDE Plasma edition matches the old login screen, Plasma Login).
2. Write it to a USB stick of **8 GB or more** with Fedora Media Writer.
3. In the BIOS (F2), keep Secure Boot on. Boot the USB (Esc for the boot menu).
4. Install. If you're replacing Windows completely, choose "Reclaim space" / delete all.
5. Create the user `ADITYA_GOD` again: some paths in the configs use `/home/ADITYA_GOD`.

## 2. Get this repo back

```bash
sudo dnf install -y git gh rsync
gh auth login                      # browser login, no token typed by hand
gh repo clone aditya-not-engineer/fedora-hyprland-setup ~/fedora-hyprland-setup
cd ~/fedora-hyprland-setup
```

## 3. Preview, then restore

```bash
./scripts/restore.sh --dry-run     # read what it will do; nothing changes
./scripts/restore.sh               # asks y/N before each of the 8 steps
```

The steps, in order:

1. **repos**: RPM Fusion, Terra, the 7 COPRs (Hyprland, asus-linux, nwg-shell, SwayNC, nerd-fonts...), Brave, Chrome
2. **packages**: the 473 dnf packages, including Hyprland, the NVIDIA akmod and the ASUS tools
3. **flatpak**: Spotify, VS Code (+ C/C++ extensions), Telegram, Heroic, LACT, mpv, Sober, Subtitle Edit
4. **extras**: `hyprmod` (pipx) and `matugen` (cargo)
5. **dotfiles**: everything into `~`; existing files are moved to `*.pre-restore-<time>`, never deleted
6. **system**: `/etc` files, one by one with a diff
7. **services**: re-enables supergfxd, lactd, nvidia-* and the rest that were on
8. **desktop**: dark mode, cursor and fonts for GTK apps

Re-run a single step: `./scripts/restore.sh --only dotfiles`

## 4. After the script

- [ ] **Reboot.** The NVIDIA driver takes a few minutes to build (akmods) on first boot.
- [ ] **Secure Boot + NVIDIA:** if `nvidia-smi` fails, enroll the signing key:
      `sudo mokutil --import /etc/pki/akmods/certs/public_key.der`, set a one-time password,
      reboot, and choose *Enroll MOK* on the blue screen.
- [ ] At the login screen, pick the **Hyprland** session.
- [ ] Reinstall the tools that aren't packages (see `snapshot/dotfiles/local-bin/`):
      oh-my-posh (`curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin`),
      Claude Code, Antigravity (`agy`).
- [ ] Cursor/icon themes: Bibata-Modern (Amber, Classic, Ice) and kora, from their GitHub
      releases into `~/.local/share/icons` (list in `snapshot/packages/user-themes-icons-fonts.txt`).
- [ ] ChatGPT desktop: download its `.rpm` again and `sudo dnf install ./chatgpt*.rpm`.
- [ ] Wallpapers: copy `Pictures/wallpapers` back from the Google Drive / USB backup.
- [ ] Sign in: browser sync, Steam (games re-download; saves come from Steam Cloud), Spotify, Telegram.
- [ ] Optional: `sudo hostnamectl set-hostname LINUX`

## If something looks wrong

- **Hyprland won't start / black screen:** switch to a TTY (Ctrl+Alt+F3), log in, run
  `Hyprland` to see the error. Usually a missing package: `sudo dnf install <name>`.
- **Waybar/Quickshell missing:** check the symlinks with `ls -l ~/.config | grep mydotfiles`.
- **Undo the dotfiles step:** every replaced item has a `*.pre-restore-<time>` copy next to it.
- **A package failed:** the install uses `--skip-unavailable`, so check its output and
  install the missing ones by hand. Names may change between Fedora releases.
