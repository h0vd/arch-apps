#!/usr/bin/env bash
# Installs the apps listed in lists/ on an Arch PC.
# Apps already installed are skipped, so it is safe to run again.
set -uo pipefail

repo="$(dirname "$(realpath "$0")")"
lists="$repo/lists"
failed=()

if [ $# -gt 0 ]; then
    echo "apps.sh takes no options; edit the files in lists/ to choose apps." >&2
    exit 1
fi
if [ "$EUID" -eq 0 ]; then
    echo "Run this as your normal user, not root; it asks for sudo when needed." >&2
    exit 1
fi
if ! command -v pacman >/dev/null; then
    echo "This installer needs Arch Linux or an Arch-based distro." >&2
    exit 1
fi

read_list() { sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$lists/$1.lst"; }

install_yay() {
    local dir ok=1
    dir="$(mktemp -d)" || return 1
    git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$dir/yay-bin" &&
        (cd "$dir/yay-bin" && makepkg -si) && ok=0
    rm -rf "$dir"
    return "$ok"
}

echo ":: Updating the system"
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
    echo ":: Enabling the multilib repo, which Steam needs"
    sudo sed -i '/^#\[multilib\]/,+1 s/^#//' /etc/pacman.conf
fi
sudo pacman -Syu --needed base-devel git || exit 1

echo ":: Installing apps from the Arch repos"
# One renamed or dropped package would fail the whole transaction, so names the
# repos no longer have are set aside first.
mapfile -t known < <(read_list pacman | grep -Fxf <(pacman -Slq))
mapfile -t gone < <(read_list pacman | grep -vFxf <(pacman -Slq))
failed+=("${gone[@]}")
if ! sudo pacman -S --needed "${known[@]}"; then
    echo ":: That did not work as one batch, trying them one at a time"
    for app in "${known[@]}"; do
        sudo pacman -S --needed "$app" || failed+=("$app")
    done
fi

echo ":: Installing apps from the AUR"
if command -v yay >/dev/null || install_yay; then
    for app in $(read_list aur); do
        yay -S --needed "$app" || failed+=("$app")
    done
else
    mapfile -t -O "${#failed[@]}" failed < <(read_list aur)
fi

echo ":: Installing Flatpaks"
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
for app in $(read_list flatpak); do
    # Any copy counts, or an app would end up installed twice, per user and system.
    flatpak info "$app" >/dev/null 2>&1 && continue
    flatpak install --user --noninteractive flathub "$app" || failed+=("$app")
done

if command -v code >/dev/null; then
    echo ":: Installing VS Code extensions"
    for ext in $(read_list vscode); do
        code --install-extension "$ext" || failed+=("$ext")
    done
fi

echo ":: Turning on the services these apps need"
for unit in docker libvirtd tailscaled mullvad-daemon lactd; do
    if systemctl cat "$unit.service" >/dev/null 2>&1; then
        sudo systemctl enable --now "$unit.service" || failed+=("$unit service")
    fi
done
for group in docker libvirt; do
    getent group "$group" >/dev/null && sudo usermod -aG "$group" "$USER"
done

echo
if [ "${#failed[@]}" -gt 0 ]; then
    echo ":: Done, except for these:"
    printf '   %s\n' "${failed[@]}"
    exit 1
fi
echo ":: Done. Log out and back in so Docker and the virtual machines work."
