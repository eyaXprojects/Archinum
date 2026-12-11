# [![Typing SVG](https://readme-typing-svg.demolab.com?font=Fira+Code&size=32&duration=2000&pause=2000&width=435&lines=Always+stable;Free+of+bloat;Designed+for+low-end;Archinum)](https://git.io/typing-svg)

> **Work in Progress:** Archinum is under active development. Core features work, though you may run into occasional bugs while using or testing certain parts of the system.

**Archinum** is an opinionated, ultra-fast, developer-focused Arch Linux desktop,
bare-metal installer, and bootable Live ISO. It is built for people who want a
clean, modular system that stays fast on real hardware — including a 2011-era
x86_64 CPU with 6 GB of RAM and OpenGL 3.3-era graphics.

Archinum is inspired by Omarchy, but it deliberately avoids Electron, Flutter,
QML shells, and heavyweight display managers in the core desktop layer. The
result is a small Wayland desktop built from native C, C++, Rust, and POSIX
shell components.

```
            _              _     _
   __ _ _ __| |_ __ _  ___| |__ (_)_ __  _   _ _ __ ___
  / _` | '__| ' \/ _` |/ __| '_ \| | '_ \| | | | '_ ` _ \
 | (_| | |  | |_) | (_| | (__| | | | | | | | |_| | | | | |
  \__,_|_|  |_|  \__,_|\___|_| |_|_|_| |_|\__,_|_| |_| |_|
```

---

## Design targets

| Constraint | Target | How Archinum meets it |
| --- | --- | --- |
| RAM at idle | **under 450 MB** | foot server, Waybar, Hyprland, mako, PipeWire; no Chromium/Electron at login |
| CPU at idle | **0–1 %** | no polling daemons beyond Waybar's 3–30 s modules, no animations when idle, on-demand Docker |
| UI responsiveness | **60 FPS** | VFR, no blur, no shadows, direct scanout where available, optional legacy safe mode |
| Boot support | **BIOS + UEFI** | hybrid ISO (syslinux + systemd-boot); installer writes systemd-boot on UEFI and GRUB on BIOS |
| Graphics | **Intel / AMD / NVIDIA FOSS** | Mesa, Vulkan (Intel, AMD, NVIDIA Nouveau, software), Xwayland, Legacy GPU auto-safe-mode |
| Memory pressure | **graceful** | zram-generator with zstd, earlyoom tuned for desktop survival, tiny journal, capped tmpfs |
| Upgrades | **reversible** | Btrfs + snapper + snap-pac pre/post snapshots |
| User customisation | **update-safe** | system defaults in `/usr/share/archinum`; user overrides and generated theme data in `~/.config/archinum` |

The performance subsystem is designed around a **6 GB / 2011 CPU** baseline but
scales up to modern hardware without special cases.

---

## What's inside

### Desktop

- **Hyprland** — modular configuration with VFR enabled, blur/shadows disabled,
  lightweight bezier animations, and an automatic legacy-GPU safe mode.
- **Waybar** — native C++ bar with workspaces, window title, CPU, RAM,
  temperature, network, audio, backlight, battery, and clock modules.
- **Fuzzel** — native Wayland application launcher and dmenu backend.
- **foot** — terminal in server/client mode: `foot --server` runs as a user unit
  and `footclient` opens windows with effectively zero startup latency.
- **Neovim** — lazy-loaded `lazy.nvim` configuration with LSP, Treesitter,
  fzf-lua, and theme synchronisation.
- **mako / hyprlock / hypridle** — notifications, lock screen, idle actions.
  The lock screen and idle daemon belong to the installed system; the Live ISO
  leaves them out so a live session never locks itself while idling.
- **Thunar + Yazi** — GUI and terminal file managers.
- **Chromium** — wrapped with VA-API and low-memory flags.
- **mpv + imv** — video and image viewers.

### Look
<img width="1366" height="692" alt="Screenshot_20261211_142307" src="https://github.com/user-attachments/assets/25eb44ce-eab6-4b86-82a2-8d29b9e97a9b" />
<img width="1366" height="692" alt="Screenshot_20261211_141949" src="https://github.com/user-attachments/assets/c11d8519-bd95-4a5b-9fbf-42de63723d4d" />
<img width="1366" height="691" alt="Screenshot_20261211_141733" src="https://github.com/user-attachments/assets/b9d2165e-8ace-4668-b561-7f8b9ab40111" />


### Developer tooling

`tmux`, `lazygit`, `fzf`, `zoxide`, `ripgrep`, `fd`, `bat`, `eza`, `btop`,
`gh` (GitHub CLI), `mise`, Docker (socket-activated; the daemon does not run
until a container command is issued), `git`, OpenSSH, and a complete C/C++
toolchain via `base-devel`.

Language runtimes are installed on demand with `mise`:

```sh
archinum install dev
```

### The `archinum` CLI

```sh
archinum menu                     # Fuzzel control palette (Super + Alt + Space)
archinum update                   # snapshot -> mirrors -> update -> deploy/migrations -> hooks
archinum theme list               # list bundled themes
archinum theme set tokyo-night    # hot-reload all theme-aware components
archinum install dev|editor|ai|gaming
archinum doctor                   # hardware and system health report
archinum hook post-boot           # run ~/.config/archinum/hooks/post-boot.d/*
archinum terminal [foot|alacritty|kitty]
archinum editor   [nvim|zed|helix|vim|code]
archinum power    [saver|balanced|performance|status]
archinum wallpaper                # apply the active theme background
archinum keys                     # keybinding cheat sheet (Super + K)
archinum version
```

Key bindings are also available in a searchable cheat sheet with `Super + K`
and via `bin/archinum-keys`.

---

## Quick start

### Requirements

Build the ISO on an Arch Linux host with:

```sh
sudo pacman -S --needed archiso
```

`archiso` 92+ can also build as an unprivileged user in a user namespace. The
build script always uses that supported rootless flow when it is not already
root; it never consumes an interactive `sudo` prompt. The work tree and pacman
cache live under `./build` on the real disk, never in `/tmp`.

### Build the Live ISO

```sh
git clone https://github.com/archinum/archinum.git
cd archinum
./install.sh
```

The result is:

```
./dist/archinum-x86_64.iso
./dist/archinum-x86_64.iso.sha256
```

The ISO is hybrid: it boots on **Legacy BIOS** and **UEFI** systems, includes
both `linux` and `linux-lts`, full Linux firmware (including SOF audio
firmware), Intel and AMD microcode, and broad open-source GPU / network /
storage drivers.

Write it to a USB drive:

```sh
sudo dd if=./dist/archinum-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

> Replace `/dev/sdX` with the USB device, never a partition. This erases the
> target device.

### Live session

The Live ISO boots automatically into the Archinum desktop as the `archinum`
user. The live user has passwordless `sudo` (expected for a live installer
medium). Network is managed by NetworkManager:

```sh
nmtui
```

The desktop includes the disk installer:

```sh
archinum-install-disk
# or from the palette: Super + Alt + Space -> Install Archinum to disk
```

### Install to bare metal

`archinum-install-disk` is interactive and intentionally conservative:

1. Lists candidate disks and refuses mounted targets.
2. Partition layout: 1 MiB BIOS boot (BIOS only) + 512 MiB EFI + Btrfs root.
3. Btrfs subvolumes: `@`, `@home`, `@snapshots`, `@var_log`,
   `@var_cache_pacman`.
4. `pacstrap` installs the universal Archinum package set, including both
   kernels and firmware.
5. `systemd-boot` entries are written for **linux** and **linux-lts** on UEFI;
   GRUB entries are written for the same kernels on BIOS.
6. The target is configured with locale, timezone, hostname, user, sudo, zram,
   earlyoom, scheduler tuning, snapper, and the complete desktop.
7. The installer prints the bootloader result and unmounts everything.

There is no default root password: root is locked and the first user is placed
in `wheel`. Use `sudo` for administrative tasks.

### Deploy on an existing Arch installation

```sh
sudo ./install.sh --deploy
```

This applies the Archinum package set, system configuration, performance
tuning, snapper policy (when the root filesystem is Btrfs), desktop defaults,
and user-level seeds. Existing user configuration is **not** clobbered: files
are seeded only when absent.

Useful flags:

```sh
sudo ./install.sh --deploy --skip-packages   # config changes only
sudo ./install.sh --deploy --yes             # no prompts
./install.sh --check                         # validate the repository only
```

---

## Repository layout

```
archinum/
├── README.md
├── VERSION
├── install.sh                 # ISO builder (default) and deploy entry point
├── bin/
│   ├── archinum               # main CLI and Fuzzel control palette
│   ├── archinum-gpu-detect    # legacy GPU detection and safe mode
│   ├── archinum-keys          # keybinding cheat sheet
│   ├── archinum-install-disk  # interactive bare-metal installer
│   ├── archinum-session       # Wayland session wrapper
│   ├── archinum-battery-low   # battery hook dispatcher
│   └── archinum-chromium      # VA-API / low-memory Chromium wrapper
├── install/
│   ├── lib.sh                 # shared helpers and canonical package lists
│   ├── packages.sh            # package group installer
│   ├── performance.sh         # 6 GB / 2011 CPU tuning subsystem
│   ├── desktop.sh             # system integration, user seeding, services
│   ├── dev.sh                 # mise, Docker, AI/editor/gaming installers
│   └── snapper.sh             # Btrfs snapshot policy
├── default/
│   ├── hypr/                  # Hyprland modules: monitors, general, keybinds,
│   │                          # rules, autostart, performance (Lua, not .conf)
│   ├── waybar/                # native status bar
│   ├── foot/ fuzzel/ mako/    # native Wayland components
│   ├── nvim/                  # lazy-loaded editor configuration
│   ├── tmux/ shell/ mise/     # terminal, login shell, runtime versions
│   ├── scripts/               # CPU governor helper
│   ├── system/                # /etc drop-ins for the performance subsystem
│   └── systemd/               # system and user units
├── themes/
│   ├── tokyo-night/
│   ├── catppuccin-mocha/
│   ├── gruvbox-dark/
│   └── archinum-carbon/
├── migrations/                # ordered, idempotent upgrade migrations
└── iso/                       # archiso profile
```

---

## Configuration model

Archinum separates three layers:

1. **System defaults** — `/usr/share/archinum/{default,themes,bin,install}`.
   Replaced atomically by updates.
2. **User overrides** — `~/.config/archinum/`:
   - `overrides/` — sourced by components at the end of their configuration.
   - `hooks/<event>.d/` — executable user hooks.
   - `themes/<name>/` — optional user themes that shadow bundled themes.
   - `theme/` — generated files for the active theme (managed).
   - `generated/gpu-safe-hypr.lua` — managed safe-mode fragment.
   - `gpu-safe.conf` — machine-local GPU detection result and environment.
   - `environment.conf` — extra environment variables for the session.
3. **Component configs** — `~/.config/hypr`, `~/.config/waybar`, and so on.
   They are seeded once from system defaults and belong to the user afterwards.
   Updates never overwrite them.

Because theme-aware components import generated files, `archinum theme set`
never rewrites personal component files. It writes only:
`~/.config/archinum/theme/*`, GTK CSS/settings, and the generated Hyprland
fragment.

### Overrides

```sh
mkdir -p ~/.config/archinum/overrides
cat > ~/.config/archinum/overrides/hyprland.lua <<'EOF'
-- Archinum user overrides for Hyprland.
hl.config({
    general = {
        gaps_out = 12,
    },
})
EOF
```

Hyprland 0.57 and newer read `~/.config/hypr/hyprland.lua`. It requires the
Archinum modules, then the active theme, then the GPU-safe fragment, then this
override module. Because it is loaded last, its assignments win. A legacy
`hyprland.conf` is not read; the migration leaves a short note next to it.

For the shell, add anything to `~/.config/archinum/shellrc`.

Environment overrides go in `~/.config/archinum/environment.conf`.

### Themes

Bundled themes are complete: Hyprland borders, Waybar CSS variables, foot
palette, Fuzzel palette, mako colours, a generated Neovim colour scheme, GTK
CSS, shell prompt colours, and a background colour.

```sh
archinum theme list
archinum theme set catppuccin-mocha
```

The command validates the name, rejects path traversal, writes atomically,
reloads Hyprland and Waybar, reloads mako, updates GTK settings, updates the
desktop background, and tells Neovim to re-source the palette on focus. It
runs the `theme-set` hook afterwards.

Foot is a special case: `foot --server` snapshots its configuration at startup.
Archinum writes the new palette and restarts an **idle** foot server (no client
windows); terminals that are already open keep their palette until they are
closed. This is a deliberate trade-off: terminating a user's running shells to
repaint a terminal is never acceptable.

### Hooks

Four hook events are defined. A hook is any executable file directly inside the
event directory. Files run in lexical order, receive the event name as `$1`,
and have `ARCHINUM_HOOK_EVENT` in the environment.

```sh
mkdir -p ~/.config/archinum/hooks/post-update.d
cat > ~/.config/archinum/hooks/post-update.d/50-rebuild-docs.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "system updated at $(date -Is)" >> "$HOME/.local/state/archinum/update.log"
EOF
chmod +x ~/.config/archinum/hooks/post-update.d/50-rebuild-docs.sh
```

Events:

| Event | Trigger |
| --- | --- |
| `post-boot` | Hyprland autostart, once per graphical session |
| `post-update` | after `archinum update` completes |
| `theme-set` | after a successful theme switch (theme name in `$2`) |
| `battery-low` | battery reaches 10% while discharging (once per low event) |

---

## Performance subsystem

`install/performance.sh` applies and enables:

### zram swap

`/etc/systemd/zram-generator.conf`:

```ini
[zram0]
zram-size = ram * 0.75
compression-algorithm = zstd
swap-priority = 100
```

On a 6 GB machine this creates a 4.5 GB compressed swap device. With zstd and
`vm.page-cluster=0`, Archinum avoids SSD thrashing while retaining headroom for
browser spikes.

### sysctl

`/etc/sysctl.d/99-archinum-performance.conf`:

```ini
vm.swappiness=180
vm.page-cluster=0
vm.vfs_cache_pressure=50
vm.dirty_ratio=10
vm.dirty_background_ratio=5
```

Additional safe tuning includes `vm.min_free_kbytes`, watermark scaling,
inotify watches for large repositories, and `vm.max_map_count` for games.

### OOM protection

`earlyoom` is configured to terminate runaway browser/compiler processes before
the desktop freezes:

```sh
-m 5 -s 5 \
--avoid '(^|/)(Hyprland|foot|nvim|systemd)$' \
--prefer '(^|/)(chromium|chrome|node)$'
```

`systemd-oomd` is masked to avoid competing policies.

### CPU and I/O

- `irqbalance` spreads interrupts on older multi-core CPUs.
- `ananicy-cpp` lowers latency for `Hyprland`, `foot`, `waybar`, `mako`,
  `pipewire`, and raises background compiler/browser helpers to batch/idle.
- A boot-time unit sets `schedutil` on every CPU policy that supports it.
- `/etc/udev/rules.d/60-archinum-ioschedulers.rules` selects `kyber` (or
  `mq-deadline` fallback) for SATA SSDs/HDDs and `none` for NVMe.

### Memory trimming

- journald is capped at 50 MiB (`SystemMaxUse=50M`).
- `paccache.timer` prunes the package cache weekly.
- `/tmp` is a 2 GiB capped tmpfs so a runaway build cannot starve a 6 GB
  machine.
- `profile-sync-daemon` moves the Chromium profile into a tmpfs overlay with a
  bounded disk cache configured in the Chromium wrapper.

### Legacy GPU safe mode

`archinum-gpu-detect` inspects `/sys/class/drm`, PCI IDs, DMI firmware age,
`glxinfo`, and `eglinfo`. It enables safe mode when it sees:

- a software renderer (`llvmpipe`, `softpipe`, `swrast`),
- OpenGL < 3.3,
- a pre-2013 Intel/AMD/NVIDIA GPU pattern,
- a pre-2013 platform with no usable GL info.

Safe mode writes `~/.config/archinum/gpu-safe.conf` and a managed Hyprland
fragment that disables animations, blur, shadows, rounding, and hardware
cursors, and exports `WLR_NO_HARDWARE_CURSORS=1` before Hyprland starts.

The detector runs twice: once in `archinum-session` before the compositor starts
(sysfs/lspci heuristics, trustworthy on legacy hardware) and once after login
with GL information. It is idempotent and never overrides an explicit
`ARCHINUM_FORCE_GPU=safe|hardware` environment setting.

```sh
archinum doctor                         # see the detected renderer and mode
bin/archinum-gpu-detect --force-safe    # test safe mode
bin/archinum-gpu-detect --force-hw      # force hardware mode
```

---

## Universal hardware strategy

The ISO and target package sets include:

- Kernels: `linux` and `linux-lts` (plus headers on installed systems).
- Firmware: full `linux-firmware`, `sof-firmware`, `alsa-firmware`,
  `wireless-regdb`.
- Microcode: `intel-ucode` and `amd-ucode`.
- Graphics: `mesa`, `vulkan-intel`, `vulkan-radeon`, `vulkan-nouveau`,
  `vulkan-swrast`, `libva-intel-driver`, `intel-media-driver`,
  `xf86-video-{intel,amdgpu,ati,nouveau}`, Xwayland.
- Networking: NetworkManager, iwd, wpa_supplicant, ModemManager, `iw`,
  `ethtool`, Bluetooth (`bluez`).
- Storage: Btrfs, XFS, ext4, F2FS, exFAT, NTFS, LVM2, mdadm, dm-crypt,
  smartmontools, NVMe CLI.
- Audio: PipeWire + WirePlumber + ALSA firmware/utilities.

The live ISO uses the latest kernel by default; an LTS entry is present in the
repository and on installed systems. The installer writes both boot entries.

---

## Snapper and rollback

On Btrfs root filesystems, `install/snapper.sh`:

- creates a `root` snapper config if absent,
- limits timeline snapshots and total usage,
- enables timeline and cleanup timers,
- installs `snap-pac` hooks for pre/post pacman snapshots.

`archinum update` creates a named pre-update snapshot before touching packages
and a post-update snapshot after migrations complete.

The installer creates `@snapshots` and mounts it at `/.snapshots`. From a live
USB, list snapshots with `sudo snapper -c root list` and roll back by booting
the ISO and mounting the Btrfs top-level (see below).

```sh
# Example rollback outline — use the exact device and snapshot number from
# `snapper list`; this is destructive to the current root subvolume.
sudo mount -o subvolid=5 /dev/disk/by-uuid/<UUID> /mnt
sudo mv /mnt/@ /mnt/@.broken-$(date +%s)
sudo btrfs subvolume snapshot /mnt/@snapshots/<N>/snapshot /mnt/@
```

---

## Live ISO internals

`./install.sh`:

1. Verifies that `archiso` 92+ and the official `releng` profile are installed.
2. Copies the `releng` profile into `build/profile`, then overlays `iso/`
   (`profiledef.sh`, `packages.x86_64`, `pacman.conf`, `airootfs`, boot
   branding, and the LTS boot entry).
3. Copies the repository to `/usr/share/archinum` inside the ISO and creates
   `/usr/local/bin` symlinks.
4. Runs `mkarchiso` with its work tree, scratch space, and pacman cache under
   `build/`, renames the artifact to `dist/archinum-x86_64.iso`, writes a
   SHA-256 checksum, and removes the temporary profile.

At ISO build time, `/root/customize_airootfs.sh`:

- creates the live `archinum` user,
- applies performance tuning (zram, earlyoom, sysctls, schedulers),
- seeds the desktop configuration and user services,
- enables NetworkManager, Bluetooth, audio sockets, and autologin on tty1.

The kernel command line is standard archiso; the Live environment uses the
read-only SquashFS plus a writable overlay for the session. No data survives a
reboot unless installed to disk.

**Live security:** autologin and passwordless sudo are intentional so the
installer works from the desktop without a password prompt. Do not use the Live
ISO as a persistent daily driver, and do not expose it to untrusted networks
with sensitive credentials.

---

## Validation

The repository ships a self-check used by CI and by the author:

```sh
./install.sh --check
```

It runs:

- `bash -n` on every shell script,
- ShellCheck (when installed) on every shell script,
- Lua syntax checks on Neovim, Hyprland, and theme Lua files (when `luac` is available),
- strict JSON validation of Waybar's configuration,
- package-list presence checks with `pacman -Si`,
- verification that every bundled theme contains the complete component set.

During development, the same checks are available without building:

```sh
shellcheck install.sh bin/* install/* migrations/*
```

---

## Manual operation

### Start a session

```sh
archinum-session
```

Logging in on tty1 starts a session automatically. Set
`ARCHINUM_NO_AUTOSTART=1` to disable that behaviour for a login.

### Alternate terminals

```sh
archinum terminal kitty       # installs kitty if needed, then makes it default
archinum terminal alacritty
archinum terminal foot        # returns to footclient + foot.service
```

`Super + Return` always uses fast footclient. `Super + Shift + Return` launches
the configured default terminal.

### Alternate editors

```sh
archinum editor zed
archinum editor helix
archinum editor vim
archinum editor code
archinum editor nvim
```

### Power profiles

```sh
archinum power status
archinum power saver
archinum power balanced
archinum power performance
```

The command writes cpufreq governors and energy-performance preferences through
`sudo`. On hardware without cpufreq support it reports that clearly instead of
pretending to change anything.

---

## Troubleshooting

### The screen is slow or tear-heavy on old hardware

Check whether safe mode was detected:

```sh
archinum doctor
cat ~/.config/archinum/gpu-safe.conf
```

Force it and restart the session:

```sh
bin/archinum-gpu-detect --force-safe
```

### A theme did not apply everywhere

```sh
archinum theme set archinum-carbon
hyprctl reload
systemctl --user restart foot.service   # only when no terminals are open
```

Some applications cache GTK themes; restart them. Chromium always needs a
restart for GTK colour changes.

### The ISO build fails because `mkarchiso` refuses to run as non-root

Install `archiso` 92 or newer. Current archiso supports rootless builds via
user namespaces. If your kernel disables unprivileged user namespaces, run the
build with passwordless sudo:

```sh
sudo ./install.sh
```

### Network is not connected in the live session

```sh
nmtui
```

If firmware is missing for a very recent card, use a USB Ethernet adapter or
install the vendor firmware package. Full `linux-firmware` is already present.

### Login starts a shell instead of Hyprland

```sh
archinum-session
journalctl --user -b -u foot.service
cat ~/.local/state/archinum/session.log
```

Check that the user is in the `video`, `input`, `audio`, and `render` groups.

---

## License

Archinum is released under the MIT License. See [LICENSE](LICENSE).

## Credits

Archinum stands on the shoulders of the Arch Linux, Hyprland, Waybar, foot,
Fuzzel, Neovim, and archiso communities. It is an independent project and is not
affiliated with Omarchy or Arch Linux.
