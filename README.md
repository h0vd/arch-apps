# Arch apps

Installs all my apps on another Arch PC.

```bash
sudo pacman -S --needed git
git clone https://github.com/h0vd/arch-apps.git
cd arch-apps
./apps.sh
```

The apps are plain lists in `lists/`; delete a line to skip an app:

| File | Source |
|---|---|
| `pacman.lst` | Arch repos |
| `aur.lst` | AUR (sets up `yay` if it is missing) |
| `flatpak.lst` | Flathub |
| `vscode.lst` | VS Code extensions |

Apps that fail are listed at the end, and it is safe to run again. It also turns on the
Docker, libvirt, Tailscale, Mullvad and LACT services, and adds you to the `docker` and
`libvirt` groups. Graphics drivers, kernels and CUDA are left out because they depend on
the hardware.

My desktop setup is separate: [hyprland-config](https://github.com/h0vd/hyprland-config).
