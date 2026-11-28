#!/usr/bin/env bash
# Rebuild this Fedora + Hyprland setup on a fresh Fedora install from snapshot/.
#
#   ./scripts/restore.sh --dry-run   show every action, change nothing  (try first)
#   ./scripts/restore.sh             ask before each step
#   ./scripts/restore.sh --yes       run every step without asking
#   ./scripts/restore.sh --only dotfiles   run one step (repos|packages|flatpak|
#                                          extras|dotfiles|system|services|desktop)
#
# Never deletes your files: anything it would overwrite in ~ is moved to
# <name>.pre-restore-<timestamp> first.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SNAP="$REPO/snapshot"
TS="$(date +%Y%m%d-%H%M%S)"
DRY=0; YES=0; ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --yes) YES=1 ;;
    --only) ONLY="$2"; shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown option: $1"; exit 2 ;;
  esac; shift
done

[ -d "$SNAP" ] || { echo "No snapshot/ folder in $REPO"; exit 1; }
[ "$(id -u)" = 0 ] && { echo "Run as your normal user (it uses sudo when needed)."; exit 1; }

run()  { if [ $DRY = 1 ]; then printf '    [dry] %s\n' "$*"; else "$@"; fi; }
ask()  { [ $YES = 1 ] || [ $DRY = 1 ] && return 0; read -rp "==> $1 [y/N] " a; [[ $a =~ ^[Yy] ]]; }
step() { [ -z "$ONLY" ] || [ "$ONLY" = "$1" ]; }
hdr()  { printf '\n\033[1;36m### %s\033[0m\n' "$1"; }

# Put SRC at DEST, moving anything already at DEST aside first.
place() {
  local src="$1" dest="$2"
  if [ -e "$dest" ] || [ -L "$dest" ]; then run mv "$dest" "$dest.pre-restore-$TS"; fi
  run mkdir -p "$(dirname "$dest")"
  run cp -a "$src" "$dest"
}

# ---------------------------------------------------------------------------
if step repos; then hdr "1. Repositories (RPM Fusion, Terra, COPRs, Brave, Chrome)"
  if ask "Add the third-party repositories?"; then
    FV="$(rpm -E %fedora)"
    run sudo dnf install -y \
      "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$FV.noarch.rpm" \
      "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$FV.noarch.rpm"
    run sudo dnf install -y --nogpgcheck --repofrompath "terra,https://repos.fyralabs.com/terra$FV" terra-release
    run sudo dnf install -y fedora-workstation-repositories
    run sudo dnf config-manager setopt google-chrome.enabled=1
    while read -r c; do [ -n "$c" ] && run sudo dnf copr enable -y "$c"; done < "$SNAP/packages/copr.txt"
    for f in "$SNAP"/packages/repo-files/*.repo; do
      case "$(basename "$f")" in _copr:*) continue ;; esac   # handled by copr enable
      run sudo cp "$f" /etc/yum.repos.d/
    done
    run sudo dnf makecache
  fi
fi

# ---------------------------------------------------------------------------
if step packages; then hdr "2. DNF packages ($(wc -l < "$SNAP/packages/dnf-userinstalled.txt") user-installed)"
  if ask "Install all saved dnf packages? (takes a while; NVIDIA driver included)"; then
    # shellcheck disable=SC2046
    run sudo dnf install -y --skip-unavailable --skip-broken $(grep -v '^$' "$SNAP/packages/dnf-userinstalled.txt")
  fi
fi

# ---------------------------------------------------------------------------
if step flatpak; then hdr "3. Flatpak apps"
  if ask "Install Flatpak apps from Flathub?"; then
    run flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    # shellcheck disable=SC2046
    run flatpak install -y flathub $(cat "$SNAP/packages/flatpak-apps.txt")
    if [ -s "$SNAP/packages/vscode-extensions.txt" ]; then
      while read -r e; do run flatpak run com.visualstudio.code --install-extension "$e"; done < "$SNAP/packages/vscode-extensions.txt"
    fi
  fi
fi

# ---------------------------------------------------------------------------
if step extras; then hdr "4. pipx / cargo / npm tools"
  if ask "Install pipx, cargo and npm global tools?"; then
    while read -r name _; do [ -n "$name" ] && run pipx install "$name"; done < "$SNAP/packages/pipx.txt"
    while read -r name; do [ -n "$name" ] && run cargo install "$name"; done < "$SNAP/packages/cargo.txt"
    while read -r name; do [ -n "$name" ] && run sudo npm install -g "$name"; done < "$SNAP/packages/npm-global.txt"
  fi
fi

# ---------------------------------------------------------------------------
if step dotfiles; then hdr "5. Dotfiles (Hyprland, ML4W, Waybar, Kitty, Rofi, shells, KDE...)"
  if ask "Restore dotfiles into your home folder?"; then
    D="$SNAP/dotfiles"
    # ML4W tree + the ~/.config symlinks that point into it
    place "$D/mydotfiles/com.ml4w.dotfiles.stable" "$HOME/.mydotfiles/com.ml4w.dotfiles.stable"
    while IFS=$'\t' read -r name target; do
      [ -n "$name" ] || continue
      dest="$HOME/.config/$name"
      if [ -e "$dest" ] || [ -L "$dest" ]; then run mv "$dest" "$dest.pre-restore-$TS"; fi
      run ln -s "$target" "$dest"
    done < "$D/config-symlinks.tsv"
    # Plain ~/.config items
    for item in "$D"/config/* "$D"/config/.[!.]*; do
      [ -e "$item" ] && place "$item" "$HOME/.config/$(basename "$item")"
    done
    for f in "$D"/home/.[!.]*; do [ -e "$f" ] && place "$f" "$HOME/$(basename "$f")"; done
    for f in "$D"/local-bin/*; do
      case "$(basename "$f")" in SYMLINKS.tsv|BINARIES-reinstall.txt) continue ;; esac
      place "$f" "$HOME/.local/bin/$(basename "$f")"
    done
    for f in "$D"/local-share/applications/*; do
      [ -e "$f" ] && place "$f" "$HOME/.local/share/applications/$(basename "$f")"
    done
    VS="$HOME/.var/app/com.visualstudio.code/config/Code/User"
    for f in "$D"/flatpak/vscode/*; do [ -e "$f" ] && place "$f" "$VS/$(basename "$f")"; done
    [ -d "$D/flatpak/mpv" ] && place "$D/flatpak/mpv" "$HOME/.var/app/io.mpv.Mpv/config/mpv"
    run mkdir -p "$HOME/Pictures/wallpapers"
    for f in "$D"/wallpaper-current/*; do
      [ -e "$f" ] && [ ! -e "$HOME/Pictures/wallpapers/$(basename "$f")" ] && run cp -a "$f" "$HOME/Pictures/wallpapers/"
    done
  fi
fi

# ---------------------------------------------------------------------------
if step system; then hdr "6. System files in /etc (asked one by one, with a diff)"
  find "$SNAP/system/etc" -type f | sort | while read -r src; do
    dest="${src#"$SNAP/system"}"
    case "$dest" in
      /etc/default/grub) echo "  skip $dest (the NVIDIA package sets kernel args itself; see system/kernel-cmdline.txt)"; continue ;;
      /etc/hostname) echo "  hostname: run  sudo hostnamectl set-hostname $(cat "$src")  if you want it back"; continue ;;
    esac
    if [ -f "$dest" ] && cmp -s "$src" "$dest"; then echo "  same $dest"; continue; fi
    echo "  --- $dest"; [ -f "$dest" ] && diff -u "$dest" "$src" | head -20
    if [ $DRY = 1 ]; then printf '    [dry] sudo install -D -m644 %s %s\n' "$src" "$dest"; continue; fi
    if [ $YES = 1 ]; then a=y; else read -rp "  copy to $dest? [y/N] " a </dev/tty; fi
    [[ $a =~ ^[Yy] ]] && { [ -f "$dest" ] && sudo cp -a "$dest" "$dest.pre-restore-$TS"; sudo install -D -m644 "$src" "$dest"; }
  done
fi

# ---------------------------------------------------------------------------
if step services; then hdr "7. Services and groups"
  if ask "Enable the services that were enabled before (only ones that exist and are off)?"; then
    while read -r u; do
      case "$u" in ''|livesys*|plasma-setup*|selinux-autorelabel*|getty@*|*@.service) continue ;; esac
      systemctl cat "$u" >/dev/null 2>&1 || continue
      [ "$(systemctl is-enabled "$u" 2>/dev/null)" = enabled ] && continue
      run sudo systemctl enable "$u"
    done < "$SNAP/system/services-enabled-system.txt"
    while read -r u; do
      [ -n "$u" ] || continue
      systemctl --user cat "$u" >/dev/null 2>&1 || continue
      [ "$(systemctl --user is-enabled "$u" 2>/dev/null)" = enabled ] && continue
      run systemctl --user enable "$u"
    done < "$SNAP/system/services-enabled-user.txt"
    while read -r g; do
      [ -n "$g" ] && [ "$g" != "$USER" ] && getent group "$g" >/dev/null && ! id -nG | grep -qw "$g" && run sudo usermod -aG "$g" "$USER"
    done < "$SNAP/system/my-groups.txt"
  fi
fi

# ---------------------------------------------------------------------------
if step desktop; then hdr "8. GTK/GNOME settings (dark mode, cursor, fonts)"
  if ask "Load saved dconf settings?"; then
    for f in "$SNAP"/desktop/*.ini; do
      path="/$(basename "$f" .ini | tr '_' '/')/"
      if [ $DRY = 1 ]; then echo "    [dry] dconf load $path < $(basename "$f")"; else dconf load "$path" < "$f"; fi
    done
  fi
fi

hdr "Done. Manual leftovers (see RESTORE.md):"
cat <<'EOF'
  - Reboot. If Secure Boot is on, enroll the akmods key so the NVIDIA driver loads
    (sudo mokutil --import /etc/pki/akmods/certs/public_key.der, then reboot -> Enroll MOK).
  - Reinstall the binaries listed in snapshot/dotfiles/local-bin/BINARIES-reinstall.txt
    and SYMLINKS.tsv (oh-my-posh, Antigravity 'agy', Claude Code).
  - Cursor/icon themes in snapshot/packages/user-themes-icons-fonts.txt (Bibata, kora).
  - ChatGPT desktop app: install its .rpm manually (it brings its own repo).
  - Log in with: gh auth login, browser sync, Steam, Spotify, Telegram.
  - Pick "Hyprland" on the login screen.
EOF
