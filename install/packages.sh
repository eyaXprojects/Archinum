#!/usr/bin/env bash
# Archinum package installer.
#
# Installs the canonical package groups from install/lib.sh. Safe to run
# repeatedly: pacman's --needed performs the idempotency check.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "${SCRIPT_DIR}/lib.sh"

usage() {
    cat <<'EOF'
Usage: packages.sh [options]

Options:
  --scope <group>   Install a group: target (default), core, desktop, dev,
                    performance, gaming, all
  --print <group>   Print a package group, one per line, and exit
  --multilib        Enable the [multilib] repository (for gaming)
  --check           Verify that every package in the target set exists
  --yes             Assume yes / non-interactive
  -h, --help        Show this help

Groups:
  target       Everything needed on an installed Archinum system
  core         Kernel, firmware, drivers, storage, base developer tools
  desktop      Hyprland, Waybar, foot, Chromium, GUI applications
  dev          Neovim, tmux, lazygit, mise, Docker, CLI tools
  performance  zram, earlyoom, irqbalance, ananicy-cpp, PSD
  gaming       Steam, gamemode, mangohud and 32-bit graphics drivers
  iso          Packages used by the Live ISO build
EOF
}

scope="target"
do_print=""
enable_multilib=0
check_only=0
assume_yes=0

while (($#)); do
    case "$1" in
        --scope) scope=${2:?--scope needs a value}; shift 2 ;;
        --print) do_print=${2:?--print needs a value}; shift 2 ;;
        --multilib) enable_multilib=1; shift ;;
        --check) check_only=1; shift ;;
        --yes) assume_yes=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) archinum_die "unknown option: $1" ;;
    esac
done

if [[ -n ${do_print} ]]; then
    archinum_packages_for "${do_print}" | sort -u
    exit 0
fi

if ! archinum_arch_linux; then
    archinum_die "this script must run on Arch Linux (or inside an Arch chroot)"
fi

if (( check_only )); then
    missing=0
    while IFS= read -r pkg; do
        if ! pacman -Si "${pkg}" >/dev/null 2>&1; then
            printf 'missing: %s\n' "${pkg}" >&2
            missing=$((missing + 1))
        fi
    done < <(archinum_packages_for "${scope}" | sort -u)
    if (( missing > 0 )); then
        archinum_die "${missing} package(s) are not available in the configured repositories"
    fi
    archinum_ok "all packages for scope '${scope}' are available"
    exit 0
fi

enable_multilib_repo() {
    if grep -q '^\[multilib\]' /etc/pacman.conf; then
        archinum_ok "multilib repository already enabled"
        return 0
    fi
    archinum_log "enabling the [multilib] repository"
    archinum_as_root sed -i \
        '/^#\[multilib\]$/,/^#Include = \/etc\/pacman\.d\/mirrorlist$/ s/^#[[:space:]]*//' \
        /etc/pacman.conf
    if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
        archinum_die "failed to enable [multilib] in /etc/pacman.conf"
    fi
    archinum_as_root pacman -Sy --noconfirm
}

if (( enable_multilib )); then
    enable_multilib_repo
fi

if (( assume_yes )); then
    export ARCHINUM_ASSUME_YES=1
fi

mapfile -t packages < <(archinum_packages_for "${scope}" | sort -u)
if ((${#packages[@]} == 0)); then
    archinum_die "package scope '${scope}' produced an empty list"
fi

if ! archinum_has pacman; then
    archinum_die "pacman is required"
fi

archinum_step "Installing ${#packages[@]} packages (${scope})"
if ! archinum_as_root pacman -S --needed --noconfirm "${packages[@]}"; then
    if [[ ! -s /var/lib/pacman/sync/core.db ]]; then
        archinum_warn "package databases are missing; initialising them"
        archinum_as_root pacman -Sy --noconfirm
        archinum_as_root pacman -S --needed --noconfirm "${packages[@]}"
    else
        archinum_die "pacman failed while installing the ${scope} package set"
    fi
fi

archinum_ok "package set '${scope}' installed"

