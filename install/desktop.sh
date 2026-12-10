#!/usr/bin/env bash
#
# Archinum desktop integration.
#
# Installs user units, seeds update-safe configuration for real users and
# /etc/skel, prepares tty1 autologin, and enables the small set of system
# services the desktop depends on. It never rewrites a user-owned file.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "${SCRIPT_DIR}/lib.sh"

autologin_user=${ARCHINUM_AUTOLOGIN_USER:-}
skip_seed=0
no_autologin=0

while (($#)); do
    case "$1" in
        --autologin-user) autologin_user=${2:?--autologin-user needs a value}; shift 2 ;;
        --skip-seed) skip_seed=1; shift ;;
        --no-autologin) no_autologin=1; shift ;;
        --help|-h)
            cat <<'EOF'
Usage: desktop.sh [options]

  --autologin-user <user>  Start Hyprland automatically on tty1 as <user>.
  --skip-seed              Do not seed /etc/skel or existing home directories.
  --no-autologin           Do not create a tty1 autologin drop-in.
EOF
            exit 0
            ;;
        *) archinum_die "unknown option: $1" ;;
    esac
done

if [[ ${EUID} -ne 0 ]]; then
    archinum_die "desktop.sh must run as root (inside the ISO chroot or with sudo)"
fi

if [[ -z ${autologin_user} && -n ${SUDO_USER:-} ]]; then
    autologin_user=${SUDO_USER}
fi
if [[ -z ${autologin_user} && -n ${ARCHINUM_TARGET_USER:-} ]]; then
    autologin_user=${ARCHINUM_TARGET_USER}
fi

archinum_step "Installing user units"
archinum_setup_user_services
archinum_ok "systemd user units installed in /usr/lib/systemd/user"

if (( ! skip_seed )); then
    archinum_step "Seeding desktop defaults"
    archinum_seed_sky /etc/skel root root
    archinum_seed_all_users /etc/passwd
    if [[ -n ${autologin_user} ]] && id "${autologin_user}" >/dev/null 2>&1; then
        user_home="$(getent passwd "${autologin_user}" | cut -d: -f6)"
        seed_user_config "${autologin_user}" "${user_home}"
    fi
    archinum_ok "desktop defaults seeded (existing files preserved)"
fi

archinum_step "Adding users to desktop device groups"
while IFS=: read -r name _ uid _ _ home shell; do
    [[ ${uid} =~ ^[0-9]+$ ]] || continue
    (( uid >= 1000 && uid < 60000 )) || continue
    case "${shell}" in */nologin|*/false|"") continue ;; esac
    [[ -d ${home} ]] || continue
    for group in video render input audio lp rfkill network power; do
        if getent group "${group}" >/dev/null 2>&1; then
            usermod -aG "${group}" "${name}" >/dev/null 2>&1 || true
        fi
    done
done </etc/passwd

archinum_step "Preparing the graphical session"
install -d -m 0755 /etc/systemd/system/getty@tty1.service.d
install -d -m 0755 /usr/local/bin
ln -sfn /usr/share/archinum/bin/archinum-session /usr/local/bin/archinum-session

# A predictable Chromium wrapper. Never replace an unrelated local binary.
if [[ ! -e /usr/local/bin/chromium || -L /usr/local/bin/chromium ]]; then
    ln -sfn /usr/share/archinum/bin/archinum-chromium /usr/local/bin/chromium
else
    archinum_warn "/usr/local/bin/chromium exists and was left untouched"
fi

if (( ! no_autologin )) && [[ -n ${autologin_user} ]] && id "${autologin_user}" >/dev/null 2>&1; then
    # The zz- prefix makes this drop-in apply last, so it cannot be overridden
    # by a lower-numbered or alphabetical drop-in (for example releng's
    # autologin.conf, which autologins root).
    rm -f /etc/systemd/system/getty@tty1.service.d/50-archinum-autologin.conf
    cat >/etc/systemd/system/getty@tty1.service.d/zz-archinum-autologin.conf <<EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin ${autologin_user} --noclear %I \$TERM
Type=idle
EOF
    archinum_ok "tty1 autologin configured for ${autologin_user}"
elif (( no_autologin )); then
    rm -f /etc/systemd/system/getty@tty1.service.d/50-archinum-autologin.conf \
        /etc/systemd/system/getty@tty1.service.d/zz-archinum-autologin.conf
    archinum_ok "tty1 autologin disabled"
else
    archinum_warn "no valid autologin user selected; tty1 login remains manual"
fi

cat >/etc/systemd/system/getty@tty1.service.d/60-archinum-defaults.conf <<'EOF'
[Service]
# Hyprland is started by the user's bash_profile on tty1. Keeping agetty in
# front of it gives a usable text console when the compositor cannot start.
TTYReset=no
TTYVHangup=no
EOF

if command -v systemctl >/dev/null 2>&1; then
    systemctl enable getty@tty1.service >/dev/null 2>&1 || true
    for unit in NetworkManager.service bluetooth.service systemd-timesyncd.service; do
        systemctl enable "${unit}" >/dev/null 2>&1 || true
    done
    systemctl daemon-reload >/dev/null 2>&1 || true
fi

archinum_step "Installing desktop entry points"
install -d -m 0755 /usr/share/applications
cat >/usr/share/applications/archinum-install.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Archinum to Disk
Comment=Interactive bare-metal installer
Exec=footclient -T "Archinum installer" archinum-install-disk
Icon=drive-harddisk
Terminal=false
Categories=System;
EOF
cat >/usr/share/applications/archinum-theme.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Archinum Theme
Comment=Switch the desktop colour theme
Exec=footclient -T "Archinum themes" archinum theme menu
Icon=preferences-desktop-theme
Terminal=false
Categories=Settings;
EOF
archinum_ok "desktop integration complete"
