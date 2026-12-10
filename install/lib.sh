#!/usr/bin/env bash
# shellcheck shell=bash
#
# Archinum shared library.
#
# This file is sourced by the installer, the CLI, and the live ISO build. It
# contains the canonical package lists and the user-configuration seeder so
# those policies live in exactly one place.

set -euo pipefail

# shellcheck disable=SC2034
ARCHINUM_VERSION="$(cat "${ARCHINUM_REPO_ROOT:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)}/VERSION" 2>/dev/null || printf '0.0.0\n')"

if [[ -z ${ARCHINUM_REPO_ROOT:-} ]]; then
    ARCHINUM_REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fi

if [[ -z ${ARCHINUM_DATA_DIR:-} ]]; then
    if [[ -d /usr/share/archinum/default ]]; then
        ARCHINUM_DATA_DIR="/usr/share/archinum"
    else
        ARCHINUM_DATA_DIR="${ARCHINUM_REPO_ROOT}"
    fi
fi

readonly ARCHINUM_DEFAULT_THEME="${ARCHINUM_DEFAULT_THEME:-archinum-carbon}"
readonly ARCHINUM_SYSTEM_BIN_DIR="/usr/local/bin"

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

if [[ -t 1 && ${NO_COLOR:-} == "" ]]; then
    ARCHINUM_C_RESET=$'\033[0m'
    ARCHINUM_C_BOLD=$'\033[1m'
    ARCHINUM_C_BLUE=$'\033[38;5;75m'
    ARCHINUM_C_GREEN=$'\033[38;5;114m'
    ARCHINUM_C_YELLOW=$'\033[38;5;179m'
    ARCHINUM_C_RED=$'\033[38;5;203m'
else
    ARCHINUM_C_RESET=""
    ARCHINUM_C_BOLD=""
    ARCHINUM_C_BLUE=""
    ARCHINUM_C_GREEN=""
    ARCHINUM_C_YELLOW=""
    ARCHINUM_C_RED=""
fi

archinum_log() {
    printf '%s[archinum]%s %s\n' "${ARCHINUM_C_BLUE}" "${ARCHINUM_C_RESET}" "$*"
}

archinum_ok() {
    printf '%s[  ok  ]%s %s\n' "${ARCHINUM_C_GREEN}" "${ARCHINUM_C_RESET}" "$*"
}

archinum_warn() {
    printf '%s[ warn ]%s %s\n' "${ARCHINUM_C_YELLOW}" "${ARCHINUM_C_RESET}" "$*" >&2
}

archinum_die() {
    printf '%s[ fail ]%s %s\n' "${ARCHINUM_C_RED}" "${ARCHINUM_C_RESET}" "$*" >&2
    exit 1
}

archinum_step() {
    printf '\n%s==>%s %s%s%s\n' "${ARCHINUM_C_BLUE}" "${ARCHINUM_C_RESET}" "${ARCHINUM_C_BOLD}" "$*" "${ARCHINUM_C_RESET}"
}

# ---------------------------------------------------------------------------
# Environment helpers
# ---------------------------------------------------------------------------

archinum_is_root() {
    [[ ${EUID:-$(id -u)} -eq 0 ]]
}

archinum_has() {
    command -v "$1" >/dev/null 2>&1
}

archinum_require() {
    local cmd
    for cmd in "$@"; do
        archinum_has "${cmd}" || archinum_die "required command not found: ${cmd}"
    done
}

# Run a command as root. In the Live ISO and chroot the caller is already root;
# on an installed system sudo is used. Never silently pretend to succeed.
archinum_as_root() {
    if archinum_is_root; then
        "$@"
    elif archinum_has sudo; then
        sudo "$@"
    else
        archinum_die "root privileges required for: $*"
    fi
}

archinum_confirm() {
    local prompt="${1:-Continue?}" answer
    if [[ ${ARCHINUM_ASSUME_YES:-0} == 1 ]]; then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        return 1
    fi
    printf '%s [y/N] ' "${prompt}"
    read -r answer
    [[ ${answer:-} =~ ^[Yy]([Ee][Ss])?$ ]]
}

archinum_arch_linux() {
    [[ -f /etc/arch-release ]]
}

archinum_is_btrfs() {
    [[ "$(findmnt -n -o FSTYPE / 2>/dev/null || true)" == "btrfs" ]]
}

archinum_current_home() {
    printf '%s\n' "${HOME:?HOME is not set}"
}

archinum_config_home() {
    printf '%s\n' "${XDG_CONFIG_HOME:-${HOME}/.config}"
}

archinum_state_home() {
    printf '%s\n' "${XDG_STATE_HOME:-${HOME}/.local/state}"
}

archinum_ensure_dir() {
    local dir=$1
    [[ -d ${dir} ]] || mkdir -p "${dir}"
}

# Enable a system unit when it exists. Idempotent and safe in a chroot.
archinum_enable_unit() {
    local unit=$1
    if archinum_has systemctl; then
        if systemctl enable "${unit}" >/dev/null 2>&1; then
            return 0
        fi
        archinum_warn "could not enable unit: ${unit}"
    fi
    return 1
}

archinum_disable_unit() {
    local unit=$1
    if archinum_has systemctl; then
        systemctl disable "${unit}" >/dev/null 2>&1 || true
    fi
}

archinum_mask_unit() {
    local unit=$1
    if archinum_has systemctl; then
        systemctl mask "${unit}" >/dev/null 2>&1 || true
    fi
}

# Install an executable symlink in /usr/local/bin, replacing stale links only.
archinum_link_command() {
    local name=$1 target=$2 dest
    dest="${ARCHINUM_SYSTEM_BIN_DIR}/${name}"
    install -d -m 0755 "${ARCHINUM_SYSTEM_BIN_DIR}"
    if [[ -L ${dest} && "$(readlink "${dest}")" == "${target}" ]]; then
        return 0
    fi
    ln -sfn "${target}" "${dest}"
}

# Append a guarded block to a file unless the marker already exists.
# $1 file, $2 marker, $3 block (without marker lines)
archinum_append_block() {
    local file=$1 marker=$2 block=$3
    archinum_ensure_dir "$(dirname -- "${file}")"
    touch "${file}"
    if grep -Fq -- "${marker}" "${file}"; then
        return 0
    fi
    {
        printf '\n# >>> %s >>>\n' "${marker}"
        printf '%s\n' "${block}"
        printf '# <<< %s <<<\n' "${marker}"
    } >>"${file}"
}

# ---------------------------------------------------------------------------
# Canonical package groups
# ---------------------------------------------------------------------------

# Kernel, firmware, microcode, graphics, audio, networking, storage, and base
# userland. Shared by the ISO, fresh installs, and existing-system deploys.
readonly -a ARCHINUM_CORE_PACKAGES=(
    base
    base-devel
    archlinux-keyring
    linux
    linux-lts
    linux-firmware
    linux-firmware-marvell
    linux-firmware-qcom
    intel-ucode
    amd-ucode
    mkinitcpio
    sof-firmware
    alsa-firmware
    alsa-utils
    alsa-plugins
    wireless-regdb
    mesa
    vulkan-intel
    vulkan-radeon
    vulkan-nouveau
    vulkan-swrast
    vulkan-icd-loader
    libva-intel-driver
    intel-media-driver
    libva-utils
    libvdpau
    xf86-video-intel
    xf86-video-amdgpu
    xf86-video-ati
    xf86-video-nouveau
    xorg-xwayland
    mesa-utils
    wayland-utils
    networkmanager
    iwd
    wpa_supplicant
    iw
    ethtool
    modemmanager
    iptables
    dhcpcd
    bluez
    bluez-utils
    btrfs-progs
    xfsprogs
    f2fs-tools
    e2fsprogs
    dosfstools
    exfatprogs
    ntfs-3g
    lvm2
    mdadm
    cryptsetup
    smartmontools
    nvme-cli
    gptfdisk
    parted
    snapper
    snap-pac
    zram-generator
    earlyoom
    irqbalance
    ananicy-cpp
    profile-sync-daemon
    fuse-overlayfs
    pacman-contrib
    reflector
    sudo
    openssh
    rsync
    git
    curl
    wget
    jq
    unzip
    zip
    7zip
    less
    man-db
    man-pages
    bash-completion
    nano
    pciutils
    usbutils
    dmidecode
    lm_sensors
)

# The graphical desktop and native applications.
readonly -a ARCHINUM_DESKTOP_PACKAGES=(
    hyprland
    hyprlock
    hypridle
    xdg-desktop-portal
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    waybar
    fuzzel
    mako
    foot
    foot-terminfo
    swaybg
    grim
    slurp
    wl-clipboard
    cliphist
    wlr-randr
    pipewire
    pipewire-pulse
    pipewire-alsa
    pipewire-jack
    wireplumber
    libpulse
    pavucontrol
    brightnessctl
    playerctl
    libnotify
    polkit-gnome
    xdg-utils
    xdg-user-dirs
    adwaita-icon-theme
    adwaita-cursors
    hicolor-icon-theme
    gnome-themes-extra
    ttf-dejavu
    ttf-jetbrains-mono-nerd
    noto-fonts-emoji
    gtk3
    gtk4
    thunar
    thunar-volman
    gvfs
    gvfs-mtp
    udisks2
    gnome-keyring
    yazi
    imv
    mpv
    chromium
)

# Developer experience. Docker is installed but socket-activated.
readonly -a ARCHINUM_DEV_PACKAGES=(
    neovim
    tmux
    lazygit
    fzf
    zoxide
    ripgrep
    fd
    bat
    eza
    btop
    github-cli
    mise
    docker
    docker-compose
    tree-sitter-cli
    lua-language-server
    lua
    python
    python-pip
)

# The performance subsystem's userspace pieces. Kept separate for auditing even
# though some entries also appear in the core set.
readonly -a ARCHINUM_PERFORMANCE_PACKAGES=(
    zram-generator
    earlyoom
    irqbalance
    ananicy-cpp
    profile-sync-daemon
    fuse-overlayfs
    pacman-contrib
    reflector
    snapper
    snap-pac
)

# Extra packages that only make sense on an installed disk.
readonly -a ARCHINUM_TARGET_PACKAGES=(
    grub
    efibootmgr
    linux-headers
    linux-lts-headers
)

# Extra packages required to build and run the Live ISO.
readonly -a ARCHINUM_ISO_PACKAGES=(
    arch-install-scripts
    mkinitcpio-archiso
    squashfs-tools
    syslinux
    grub
    efibootmgr
    memtest86+
    memtest86+-efi
    edk2-shell
)

# Extra 32-bit / gaming packages, installed only on request.
readonly -a ARCHINUM_GAMING_PACKAGES=(
    steam
    gamemode
    mangohud
    lib32-mesa
    lib32-vulkan-intel
    lib32-vulkan-radeon
)

archinum_packages_for() {
    local scope=$1
    local -a selected=()
    local -A seen=()
    local pkg

    case "${scope}" in
        core) selected=("${ARCHINUM_CORE_PACKAGES[@]}") ;;
        desktop) selected=("${ARCHINUM_DESKTOP_PACKAGES[@]}") ;;
        dev) selected=("${ARCHINUM_DEV_PACKAGES[@]}") ;;
        performance) selected=("${ARCHINUM_PERFORMANCE_PACKAGES[@]}") ;;
        target) selected=("${ARCHINUM_CORE_PACKAGES[@]}" "${ARCHINUM_DESKTOP_PACKAGES[@]}" "${ARCHINUM_DEV_PACKAGES[@]}" "${ARCHINUM_PERFORMANCE_PACKAGES[@]}" "${ARCHINUM_TARGET_PACKAGES[@]}") ;;
        iso) selected=("${ARCHINUM_CORE_PACKAGES[@]}" "${ARCHINUM_DESKTOP_PACKAGES[@]}" "${ARCHINUM_DEV_PACKAGES[@]}" "${ARCHINUM_PERFORMANCE_PACKAGES[@]}" "${ARCHINUM_ISO_PACKAGES[@]}") ;;
        gaming) selected=("${ARCHINUM_GAMING_PACKAGES[@]}") ;;
        *) archinum_die "unknown package scope: ${scope}" ;;
    esac

    for pkg in "${selected[@]}"; do
        [[ -n ${seen[${pkg}]:-} ]] && continue
        seen[${pkg}]=1
        printf '%s\n' "${pkg}"
    done
}

# ---------------------------------------------------------------------------
# User configuration seeding
# ---------------------------------------------------------------------------

archinum_copy_tree_missing() {
    local src=$1 dest=$2
    [[ -d ${src} ]] || return 0
    install -d -m 0755 "${dest}"
    cp -a -n -- "${src}/." "${dest}/" 2>/dev/null || cp -a --no-clobber -- "${src}/." "${dest}/"
}

archinum_copy_file_missing() {
    local src=$1 dest=$2
    [[ -f ${src} ]] || return 0
    [[ -e ${dest} ]] && return 0
    install -D -m 0644 -- "${src}" "${dest}"
}

archinum_seed_sky() {
    local skel=${1:-/etc/skel}
    local owner=${2:-root}
    local group=${3:-root}
    archinum_log "seeding ${skel} for future users"
    seed_user_config "${owner}" "${skel}" || archinum_warn "failed to seed ${skel}"
    chown -R "${owner}:${group}" "${skel}" 2>/dev/null || true
}

# Seed a complete, opinionated Archinum environment for one user without
# overwriting any file that already exists. Theme-generated files are the only
# files that are refreshed on a theme switch.
seed_user_config() {
    local user=${1:?user required}
    local home=${2:?home required}
    local group config ac data theme_bin shell_source
    local systemd_user

    if ! id "${user}" >/dev/null 2>&1; then
        archinum_warn "user does not exist, skipping seed: ${user}"
        return 0
    fi

    group="$(id -gn "${user}")"
    config="${home}/.config"
    ac="${config}/archinum"
    data="${ARCHINUM_DATA_DIR}"
    shell_source="${data}/default/shell/bashrc"
    systemd_user="${config}/systemd/user"

    install -d -m 0755 -o "${user}" -g "${group}" \
        "${home}" "${config}" "${ac}" \
        "${ac}/hooks" "${ac}/hooks/post-boot.d" "${ac}/hooks/post-update.d" \
        "${ac}/hooks/theme-set.d" "${ac}/hooks/battery-low.d" \
        "${ac}/overrides" "${ac}/themes" "${ac}/theme" "${ac}/generated" \
        "${config}/hypr" "${config}/waybar" "${config}/foot" "${config}/fuzzel" \
        "${config}/mako" "${config}/nvim" "${config}/tmux" "${config}/mise" \
        "${config}/gtk-3.0" "${config}/gtk-4.0" "${config}/psd" \
        "${home}/.local/bin" "${home}/.local/share" "${home}/.local/state/archinum" \
        "${home}/.cache" "${systemd_user}" \
        "${systemd_user}/default.target.wants" "${systemd_user}/timers.target.wants" \
        "${systemd_user}/sockets.target.wants"

    # Component configuration is seeded once; updates never overwrite it.
    archinum_copy_tree_missing "${data}/default/hypr" "${config}/hypr"
    archinum_copy_tree_missing "${data}/default/waybar" "${config}/waybar"
    archinum_copy_tree_missing "${data}/default/nvim" "${config}/nvim"
    archinum_copy_file_missing "${data}/default/foot/foot.ini" "${config}/foot/foot.ini"
    archinum_copy_file_missing "${data}/default/fuzzel/fuzzel.ini" "${config}/fuzzel/fuzzel.ini"
    archinum_copy_file_missing "${data}/default/mako/config" "${config}/mako/config"
    archinum_copy_file_missing "${data}/default/tmux/tmux.conf" "${config}/tmux/tmux.conf"
    archinum_copy_file_missing "${data}/default/mise/config.toml" "${config}/mise/config.toml"

    # Waybar accepts either `config` or `config.jsonc`; provide both names.
    if [[ ! -e ${config}/waybar/config.jsonc ]]; then
        archinum_copy_file_missing "${data}/default/waybar/config.jsonc" "${config}/waybar/config.jsonc"
    fi
    if [[ ! -e ${config}/waybar/config ]]; then
        ln -s config.jsonc "${config}/waybar/config"
    fi

    # GTK defaults. `archinum theme set` updates the imported palette files.
    if [[ ! -e ${config}/gtk-3.0/settings.ini ]]; then
        cat >"${config}/gtk-3.0/settings.ini" <<'EOF'
[Settings]
gtk-theme-name=Adwaita
gtk-icon-theme-name=Adwaita
gtk-font-name=JetBrainsMono Nerd Font 10
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-application-prefer-dark-theme=1
gtk-enable-animations=1
EOF
    fi
    if [[ ! -e ${config}/gtk-4.0/settings.ini ]]; then
        cp -a "${config}/gtk-3.0/settings.ini" "${config}/gtk-4.0/settings.ini"
    fi
    # GTK loads these files automatically. They import the managed palette and
    # never need to be rewritten by a theme switch.
    local gtk_version
    for gtk_version in gtk-3.0 gtk-4.0; do
        if [[ ! -e ${config}/${gtk_version}/gtk.css ]]; then
            cat >"${config}/${gtk_version}/gtk.css" <<'EOF'
/* Archinum colour palette. Personal rules can be added below the import. */
@import url("../archinum/theme/gtk.css");
EOF
        fi
    done

    # profile-sync-daemon runs per user and keeps Chromium's profile in RAM.
    if [[ ! -e ${config}/psd/psd.conf ]]; then
        cat >"${config}/psd/psd.conf" <<'EOF'
# Archinum: Chromium's profile is mirrored into RAM by profile-sync-daemon.
# The browser cache is bounded by the --disk-cache-size flag in the wrapper.
BROWSERS=(chromium)
USE_SUSPSYNC="yes"
USE_BACKUPS="yes"
BACKUP_LIMIT=3
EOF
    fi

    # Shell integration. Existing .bashrc files receive a guarded source block;
    # their contents are never rewritten.
    if [[ ! -e ${home}/.bashrc ]]; then
        cat >"${home}/.bashrc" <<EOF
# Archinum shell defaults. Personal overrides belong in
# ~/.config/archinum/shellrc.
if [[ -r ${shell_source} ]]; then
    # shellcheck source=/dev/null
    . ${shell_source}
fi
EOF
    else
        archinum_append_block "${home}/.bashrc" "archinum shell" \
            "if [[ -r ${shell_source} ]]; then . ${shell_source}; fi"
    fi

    if [[ ! -e ${home}/.bash_profile ]]; then
        archinum_copy_file_missing "${data}/default/shell/bash_profile" "${home}/.bash_profile"
    else
        # A distribution-provided .bash_profile sources .bashrc but cannot know
        # about the Archinum tty1 session. Append the guarded block exactly once.
        archinum_append_block "${home}/.bash_profile" "archinum session" \
            'if [[ -z ${WAYLAND_DISPLAY:-} && -z ${SSH_CONNECTION:-} && ${ARCHINUM_NO_AUTOSTART:-0} != 1 ]]; then
    if [[ $(tty 2>/dev/null || true) == /dev/tty1 ]] && command -v archinum-session >/dev/null 2>&1; then
        exec archinum-session
    fi
fi'
    fi
    if [[ ! -e ${home}/.hushlogin ]]; then
        : >"${home}/.hushlogin"
    fi

    # Override hook points.
    if [[ ! -e ${ac}/overrides/hyprland.lua ]]; then
        cat >"${ac}/overrides/hyprland.lua" <<'EOF'
-- Archinum user overrides for Hyprland.
-- This module is required last by ~/.config/hypr/hyprland.lua.
-- Example:
-- hl.config({
--     general = { gaps_out = 12 },
-- })
EOF
    fi
    if [[ ! -e ${ac}/overrides/hyprland.conf ]]; then
        cat >"${ac}/overrides/hyprland.conf" <<'EOF'
# Legacy override path. Hyprland 0.57 and newer read hyprland.lua only.
# Archinum keeps this file so old snippets remain readable; it is not loaded.
EOF
    fi
    if [[ ! -e ${ac}/environment.conf ]]; then
        cat >"${ac}/environment.conf" <<'EOF'
# Extra environment variables for the Archinum Wayland session.
# Sourced by archinum-session before Hyprland starts.
# Example:
# export MOZ_ENABLE_WAYLAND=1
EOF
    fi
    if [[ ! -e ${ac}/shellrc ]]; then
        cat >"${ac}/shellrc" <<'EOF'
# Personal interactive shell configuration.
# Sourced last by the Archinum bashrc. Put aliases, functions, and prompt
# tweaks here so system updates never overwrite them.
EOF
    fi
    if [[ ! -e ${ac}/hooks/README.md ]]; then
        cat >"${ac}/hooks/README.md" <<'EOF'
# Archinum hooks

Executable files in these directories run in lexical order:

- post-boot.d
- post-update.d
- theme-set.d
- battery-low.d

Each script receives the event name in `$1`. The environment contains
`ARCHINUM_HOOK_EVENT`, `ARCHINUM_HOOK_NAME`, and the normal session
environment. Keep hooks small and non-blocking; `post-boot` runs in the
background of the graphical session.
EOF
    fi

    # Preferences used by the `archinum terminal` and `archinum editor` commands.
    if [[ ! -e ${ac}/terminal ]]; then
        printf 'foot\n' >"${ac}/terminal"
    fi
    if [[ ! -e ${ac}/editor ]]; then
        printf 'nvim\n' >"${ac}/editor"
    fi

    # The managed safe-mode fragment always exists so Hyprland never sources a
    # missing file. gpu-detect replaces its contents.
    if [[ ! -e ${ac}/generated/gpu-safe-hypr.lua ]]; then
        cat >"${ac}/generated/gpu-safe-hypr.lua" <<'EOF'
-- Managed by archinum-gpu-detect. Safe mode is currently disabled.
-- Do not edit; use `archinum-gpu-detect --force-safe` or --force-hw.
EOF
    fi

    # User services. foot.service is deliberately started by Hyprland after the
    # compositor exists; the other units are safe to start at login.
    local unit link
    unit=archinum-battery.timer
    link="${systemd_user}/timers.target.wants/${unit}"
    if [[ -f /usr/lib/systemd/user/${unit} || -f ${systemd_user}/${unit} ]]; then
        ln -sfn "/usr/lib/systemd/user/${unit}" "${link}"
    fi
    unit=psd.service
    link="${systemd_user}/default.target.wants/${unit}"
    if [[ -f /usr/lib/systemd/user/${unit} ]]; then
        ln -sfn "/usr/lib/systemd/user/${unit}" "${link}"
    fi
    for unit in pipewire.socket pipewire-pulse.socket; do
        link="${systemd_user}/sockets.target.wants/${unit}"
        if [[ -f /usr/lib/systemd/user/${unit} ]]; then
            ln -sfn "/usr/lib/systemd/user/${unit}" "${link}"
        fi
    done
    if [[ -f /usr/lib/systemd/user/wireplumber.service ]]; then
        ln -sfn "/usr/lib/systemd/user/wireplumber.service" \
            "${systemd_user}/default.target.wants/wireplumber.service"
    fi

    # Apply the bundled default theme only on first seed. Users who changed a
    # theme keep it; system updates never clobber their component choice.
    if [[ ! -e ${ac}/current-theme ]]; then
        theme_bin="${data}/bin/archinum"
        if [[ -x ${theme_bin} ]]; then
            if ! HOME="${home}" XDG_CONFIG_HOME="${config}" ARCHINUM_NO_RELOAD=1 \
                "${theme_bin}" theme set "${ARCHINUM_DEFAULT_THEME}" --quiet; then
                archinum_warn "could not seed theme for ${user}"
            fi
        fi
    fi

    # Theme application may run as root while seeding another home.
    chown -R "${user}:${group}" \
        "${config}" "${home}/.local" "${home}/.bashrc" "${home}/.bash_profile" "${home}/.hushlogin" \
        2>/dev/null || true
    chmod 0700 "${home}/.local/state/archinum" 2>/dev/null || true
}

archinum_seed_all_users() {
    local passwd_file=${1:-/etc/passwd}
    local name uid home shell
    while IFS=: read -r name _ uid _ _ home shell; do
        [[ ${uid} =~ ^[0-9]+$ ]] || continue
        (( uid >= 1000 && uid < 60000 )) || continue
        case "${shell}" in
            */nologin|*/false|"") continue ;;
        esac
        [[ -d ${home} ]] || continue
        archinum_log "seeding user configuration for ${name}"
        seed_user_config "${name}" "${home}"
    done <"${passwd_file}"
}

archinum_setup_user_services() {
    # Install system-wide user units, then enable them for each user.
    local unit_src="${ARCHINUM_DATA_DIR}/default/systemd/user"
    local unit dest
    [[ -d ${unit_src} ]] || return 0
    install -d -m 0755 /usr/lib/systemd/user
    for unit in "${unit_src}"/*; do
        [[ -f ${unit} ]] || continue
        dest="/usr/lib/systemd/user/$(basename "${unit}")"
        install -m 0644 "${unit}" "${dest}"
    done
}

# vim: set ft=bash sw=4 ts=4 et:
