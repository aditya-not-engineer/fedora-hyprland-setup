#!/usr/bin/env bash
# Snapshot this Fedora + Hyprland machine into the repo so it can be rebuilt.
#
#   ./scripts/backup-configs.sh          refresh snapshot/ from the live system
#
# Re-run it whenever you change something, then commit.
#
# SAFETY: this repo is PUBLIC. Configs are copied from an ALLOWLIST only.
# Browser profiles, tokens (gh, Codex, Claude), mail/KDE-wallet/KDE-Connect,
# shell history and SSH/GPG keys are never copied. Add new entries to the
# lists below deliberately, and run scripts/secret-scan.sh before pushing.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$REPO/snapshot"
H="$HOME"

# --- what to copy -----------------------------------------------------------

# Real (non-symlinked) dirs/files under ~/.config
CONFIG_ITEMS=(
  hypr hyprlock autostart easyeffects nwg-displays nwg-look spicetify ayuz
  mimeapps.list user-dirs.dirs user-dirs.locale gtkrc gtkrc-2.0
  Trolltech.conf QtProject.conf pavucontrol.ini menus procps
  # KDE/Plasma look & behaviour (no mail, wallet, kdeconnect, RDP, history)
  kdeglobals kglobalshortcutsrc kwinrc kwinrulesrc kwinoutputconfig.json
  plasma-org.kde.plasma.desktop-appletsrc plasmashellrc plasmarc
  plasma-localerc plasmanotifyrc powerdevilrc powermanagementprofilesrc
  dolphinrc konsolerc katevirc spectaclerc okularrc arkrc kdedefaults
  ksplashrc kscreenlockerrc breezerc
)

# Files in $HOME
HOME_FILES=(
  .bashrc .bash_profile .bash_logout .zshrc .Xresources .gtkrc-2.0
  .gitconfig .nvidia-settings-rc
)

# System files (readable without root)
ETC_FILES=(
  /etc/default/grub /etc/dnf/dnf.conf /etc/environment /etc/hostname
  /etc/supergfxd.conf /etc/asusd/asusd.ron /etc/plasmalogin.conf
  /etc/modprobe.d/supergfxd.conf /etc/sysctl.d/99-sysctl.conf
  /etc/sysctl.d/99-sysrq.conf /etc/X11/xorg.conf.d/00-keyboard.conf
  /etc/lact/config.yaml
)

# Junk to skip inside copied dirs
RSYNC_EXCLUDES=(
  --exclude='*.log' --exclude='*.bak' --exclude='*.backup' --exclude='*.bad'
  --exclude='cache/' --exclude='Cache/' --exclude='.git/' --exclude='*.lock'
)

# --- helpers ----------------------------------------------------------------

log()  { printf '  %-10s %s\n' "$1" "$2"; }
copy() { # copy SRC DESTDIR  (dereferences symlinks so real content is saved)
  local src="$1" dest="$2"
  [ -e "$src" ] || { log "missing" "$src"; return 0; }
  [ -r "$src" ] || { log "no-read" "$src"; return 0; }
  mkdir -p "$dest"
  rsync -aL --delete "${RSYNC_EXCLUDES[@]}" "$src" "$dest/"
  log "saved" "${src/#$H/\~}"
}

# Start clean so deleted configs disappear from the snapshot too.
rm -rf "$OUT"
mkdir -p "$OUT"/{dotfiles,packages,system,desktop}

echo "==> Dotfiles"
for item in "${CONFIG_ITEMS[@]}"; do copy "$H/.config/$item" "$OUT/dotfiles/config"; done
for f in "${HOME_FILES[@]}"; do copy "$H/$f" "$OUT/dotfiles/home"; done

# ML4W keeps the real files in ~/.mydotfiles and symlinks them into ~/.config.
# Save that tree as-is plus the symlink map, so restore recreates the layout.
copy "$H/.mydotfiles/com.ml4w.dotfiles.stable" "$OUT/dotfiles/mydotfiles"
find "$H/.config" -maxdepth 1 -type l -printf '%f\t%l\n' | sort > "$OUT/dotfiles/config-symlinks.tsv"
log "saved" "symlink map ($(wc -l < "$OUT/dotfiles/config-symlinks.tsv") links)"

# Own scripts in ~/.local/bin (text only; binaries and symlinks are reinstalled)
mkdir -p "$OUT/dotfiles/local-bin"
for f in "$H"/.local/bin/*; do
  [ -L "$f" ] && { printf '%s\t%s\n' "$(basename "$f")" "$(readlink "$f")" >> "$OUT/dotfiles/local-bin/SYMLINKS.tsv"; continue; }
  if file -b "$f" | grep -q 'text'; then cp -a "$f" "$OUT/dotfiles/local-bin/"; log "saved" "~/.local/bin/$(basename "$f")"
  else echo "$(basename "$f")  ($(file -b "$f" | cut -d, -f1))" >> "$OUT/dotfiles/local-bin/BINARIES-reinstall.txt"; fi
done

copy "$H/.local/share/applications" "$OUT/dotfiles/local-share"

# Flatpak app configs worth keeping
copy "$H/.var/app/com.visualstudio.code/config/Code/User/settings.json" "$OUT/dotfiles/flatpak/vscode"
copy "$H/.var/app/com.visualstudio.code/config/Code/User/keybindings.json" "$OUT/dotfiles/flatpak/vscode"
copy "$H/.var/app/com.visualstudio.code/config/Code/User/snippets" "$OUT/dotfiles/flatpak/vscode"
copy "$H/.var/app/io.mpv.Mpv/config/mpv" "$OUT/dotfiles/flatpak"

# Current wallpaper(s) referenced by waypaper/hyprpaper (the big collection
# in ~/Pictures/wallpapers is too large for git; back that up separately)
mkdir -p "$OUT/dotfiles/wallpaper-current"
{
  cat "$H/.cache/ml4w/hyprland-dotfiles/current_wallpaper" 2>/dev/null; echo
  sed -n 's/^wallpaper *= *//p' "$H/.config/waypaper/config.ini" 2>/dev/null
  grep -hoE '(/|\$HOME|~)[^ "=,]*\.(jpg|jpeg|png|webp)' "$H/.config/hypr/hyprpaper.conf" 2>/dev/null
} | sed '/^$/d' | sort -u |
while IFS= read -r p; do
  p="${p/#\$HOME/$H}"; p="${p/#\~/$H}"
  [ -f "$p" ] && cp -a "$p" "$OUT/dotfiles/wallpaper-current/" && log "saved" "wallpaper $(basename "$p")"
done

echo "==> Packages"
P="$OUT/packages"
dnf repoquery --userinstalled --qf '%{name}\n' 2>/dev/null | sort -u > "$P/dnf-userinstalled.txt"
dnf repoquery --userinstalled --qf '%{name}\t%{from_repo}\n' 2>/dev/null | sort -u > "$P/dnf-userinstalled-by-repo.tsv"
dnf copr list 2>/dev/null | sed 's/ .*//' | sed 's#^copr.fedorainfracloud.org/##' > "$P/copr.txt"
dnf repolist --enabled 2>/dev/null | tail -n +2 | awk '{print $1}' > "$P/repos-enabled.txt"
mkdir -p "$P/repo-files"
for f in /etc/yum.repos.d/*.repo; do
  rpm -qf "$f" >/dev/null 2>&1 || cp "$f" "$P/repo-files/"   # only hand-added ones
done
flatpak list --app --columns=application 2>/dev/null > "$P/flatpak-apps.txt"
flatpak remotes --columns=name,url 2>/dev/null > "$P/flatpak-remotes.txt"
pipx list --short 2>/dev/null > "$P/pipx.txt" || true
cargo install --list 2>/dev/null | grep -v '^ ' | sed 's/ v.*//' > "$P/cargo.txt" || true
npm ls -g --depth=0 --parseable 2>/dev/null | tail -n +2 | xargs -r -n1 basename > "$P/npm-global.txt" || true
\ls "$H/.var/app/com.visualstudio.code/data/vscode/extensions" 2>/dev/null |
  grep -v '\.json$' | sed -E 's/-[0-9][0-9.]*(-linux-x64)?$//' > "$P/vscode-extensions.txt" || true
\ls "$H/.local/share/icons" "$H/.icons" "$H/.themes" "$H/.local/share/themes" "$H/.local/share/fonts" 2>/dev/null > "$P/user-themes-icons-fonts.txt" || true
log "saved" "$(wc -l < "$P/dnf-userinstalled.txt") dnf, $(wc -l < "$P/flatpak-apps.txt") flatpak, $(wc -l < "$P/copr.txt") copr"

echo "==> System"
S="$OUT/system"
for f in "${ETC_FILES[@]}"; do
  [ -r "$f" ] || { [ -e "$f" ] && log "no-read" "$f"; continue; }
  mkdir -p "$S$(dirname "$f")"; cp "$f" "$S$f"; log "saved" "$f"
done
sed -E 's/root=UUID=[^ ]+/root=UUID=<yours>/' /proc/cmdline > "$S/kernel-cmdline.txt"
systemctl list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{print $1}' > "$S/services-enabled-system.txt"
systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null | awk '{print $1}' > "$S/services-enabled-user.txt"
id -nG | tr ' ' '\n' > "$S/my-groups.txt"

echo "==> Desktop settings (dconf)"
for path in /org/gnome/desktop/interface/ /org/gnome/desktop/wm/preferences/ /org/gtk/settings/file-chooser/ /org/gnome/desktop/peripherals/; do
  name="$(echo "$path" | tr '/' '_' | sed 's/^_//; s/_$//')"
  dconf dump "$path" > "$OUT/desktop/$name.ini" 2>/dev/null || true
done

echo "==> Machine info"
{
  echo "# Snapshot info"
  echo
  echo "- Taken: $(date '+%Y-%m-%d %H:%M %Z')"
  echo "- OS: $(cat /etc/fedora-release)"
  echo "- Kernel: $(uname -r)"
  echo "- Hyprland: $(hyprctl version 2>/dev/null | head -1 | awk '{print $2}')"
  echo "- Machine: $(cat /sys/class/dmi/id/sys_vendor) $(cat /sys/class/dmi/id/product_name)"
  echo "- BIOS: $(cat /sys/class/dmi/id/bios_version)"
  echo "- GPUs:"; lspci | grep -iE 'vga|3d' | sed 's/^/  - /'
  echo "- Display manager: $(systemctl show -p Id --value display-manager 2>/dev/null)"
  echo "- Shell: $SHELL"
} > "$OUT/SNAPSHOT_INFO.md"

echo
echo "Done -> $OUT ($(du -sh "$OUT" | cut -f1))"
echo "Next: ./scripts/secret-scan.sh && git add -A && git commit"
