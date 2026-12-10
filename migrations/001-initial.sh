#!/usr/bin/env bash
#
# Archinum migration 001: initial installation layout.
#
# This migration is safe to run more than once. It establishes the state
# directory, removes generated files from the pre-0.1 layout, and re-applies
# the update-safe user seeder so an update from a bare Arch install gets the
# same defaults as a fresh Archinum install. Existing user files are never
# overwritten.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../install/lib.sh
. "${SCRIPT_DIR}/../install/lib.sh"

if [[ ${EUID} -ne 0 ]]; then
    archinum_die "migrations must run as root"
fi

archinum_step "Migration 001: initial Archinum layout"
install -d -m 0755 /var/lib/archinum
printf '%s\n' "${ARCHINUM_VERSION}" >/var/lib/archinum/version
archinum_ok "installed version recorded: ${ARCHINUM_VERSION}"

# 0.1 prerelease builds wrote a hyprlang fragment; Hyprland 0.57 loads Lua.
# Remove only the file this project generated. User files are left alone.
legacy_fragment_names=(
    "gpu-safe-hypr.conf"
    "gpu-safe.conf.fragment"
)
while IFS=: read -r name _ uid _ _ home shell; do
    [[ ${uid} =~ ^[0-9]+$ ]] || continue
    (( uid >= 1000 && uid < 60000 )) || continue
    case "${shell}" in */nologin|*/false|"") continue ;; esac
    [[ -d ${home}/.config/archinum ]] || continue
    for legacy in "${legacy_fragment_names[@]}"; do
        rm -f -- "${home}/.config/archinum/generated/${legacy}"
    done
done </etc/passwd

# Legacy hyprland.conf files are ignored by Hyprland 0.57 and newer. Explain
# this once per user instead of deleting a file that may contain their notes.
while IFS=: read -r name _ uid _ _ home shell; do
    [[ ${uid} =~ ^[0-9]+$ ]] || continue
    (( uid >= 1000 && uid < 60000 )) || continue
    case "${shell}" in */nologin|*/false|"") continue ;; esac
    if [[ -f ${home}/.config/hypr/hyprland.conf && ! -f ${home}/.config/hypr/hyprland.conf.archinum-readme ]]; then
        cat >"${home}/.config/hypr/hyprland.conf.archinum-readme" <<'EOF'
Hyprland 0.57 and newer read hyprland.lua, not this file.

Archinum installs its Lua configuration alongside this file and loads user
overrides from ~/.config/archinum/overrides/hyprland.lua. Move any custom
settings from hyprland.conf into that override module. See the Archinum README
section "Overrides".
EOF
        chown "${name}:$(id -gn "${name}")" \
            "${home}/.config/hypr/hyprland.conf.archinum-readme" 2>/dev/null || true
    fi
done </etc/passwd

# Re-seed missing defaults, including /etc/skel for future users. This is the
# same idempotent path used by a fresh deploy.
if [[ -d /etc/skel ]]; then
    archinum_seed_sky /etc/skel root root
fi
archinum_seed_all_users /etc/passwd

# Rewrite the active theme from the bundled source. This repairs a partially
# written theme directory after an interrupted update; it does not change the
# user's selected theme name.
while IFS=: read -r name _ uid _ _ home shell; do
    [[ ${uid} =~ ^[0-9]+$ ]] || continue
    (( uid >= 1000 && uid < 60000 )) || continue
    case "${shell}" in */nologin|*/false|"") continue ;; esac
    [[ -d ${home}/.config/archinum ]] || continue
    current="$(head -n 1 "${home}/.config/archinum/current-theme" 2>/dev/null || true)"
    if [[ -n ${current} && -x /usr/share/archinum/bin/archinum ]]; then
        runuser -u "${name}" -- env HOME="${home}" \
            XDG_CONFIG_HOME="${home}/.config" \
            XDG_STATE_HOME="${home}/.local/state" \
            ARCHINUM_NO_RELOAD=1 \
            /usr/share/archinum/bin/archinum theme set "${current}" --quiet || \
            archinum_warn "could not refresh the theme for ${name}"
    fi
done </etc/passwd

archinum_ok "migration 001 complete"
