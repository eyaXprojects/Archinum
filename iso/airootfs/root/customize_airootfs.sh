#!/usr/bin/env bash
#
# Archinum live ISO customization.
#
# This script runs inside the airootfs chroot while mkarchiso builds the ISO.
# It creates the live user, seeds the update-safe desktop configuration, and
# enables the services the Live session needs.

set -euo pipefail

export ARCHINUM_DATA_DIR=/usr/share/archinum

# mkarchiso copies airootfs without preserving modes and only restores what
# profiledef.sh lists. Re-assert the executable bits the installer relies on so
# a profile change, a different archiso version, or a hand-built rootfs cannot
# turn this script into a "Permission denied" failure.
if [[ -d ${ARCHINUM_DATA_DIR} ]]; then
    find "${ARCHINUM_DATA_DIR}" -type f \
        \( -name '*.sh' -o -path '*/bin/*' \) -exec chmod 0755 {} +
fi

# shellcheck source=/dev/null
. /usr/share/archinum/install/lib.sh

archinum_step "Creating the live user"
if ! id archinum >/dev/null 2>&1; then
    useradd --create-home --shell /bin/bash \
        --groups wheel,video,render,input,audio,lp,rfkill,network,power,storage \
        archinum
else
    usermod -aG wheel,video,render,input,audio,lp,rfkill,network,power,storage archinum
fi

# The live medium is intentionally passwordless for sudo. The account password
# exists so that a user can authenticate a local action such as installing.
printf 'archinum:archinum\n' | chpasswd
install -d -m 0755 /etc/sudoers.d
cat >/etc/sudoers.d/10-archinum-live <<'EOF'
# Archinum Live: passwordless administrative access for the installer.
archinum ALL=(ALL:ALL) NOPASSWD: ALL
Defaults:archinum !lecture
EOF
chmod 0440 /etc/sudoers.d/10-archinum-live
if command -v visudo >/dev/null 2>&1; then
    visudo -cf /etc/sudoers.d/10-archinum-live >/dev/null
fi

archinum_step "Installing desktop units and autologin"
# The releng profile autologins root on tty1. systemd applies drop-ins in
# filename order and "autologin.conf" sorts after "50-archinum-autologin.conf",
# so leaving it in place silently replaces the live session with a root shell.
rm -f /etc/systemd/system/getty@tty1.service.d/autologin.conf

# Install /usr/lib/systemd/user first, then seed the user so the unit wants are
# created against real unit files.
ARCHINUM_AUTOLOGIN_USER=archinum \
    /usr/share/archinum/install/desktop.sh --autologin-user archinum --skip-seed

archinum_step "Seeding live and skel configuration"
archinum_seed_sky /etc/skel root root
seed_user_config archinum /home/archinum

archinum_step "Applying performance policy"
/usr/share/archinum/install/performance.sh
systemctl enable NetworkManager.service >/dev/null 2>&1 || true
systemctl enable bluetooth.service >/dev/null 2>&1 || true
systemctl enable systemd-timesyncd.service >/dev/null 2>&1 || true
systemctl enable fstrim.timer >/dev/null 2>&1 || true
systemctl enable getty@tty1.service >/dev/null 2>&1 || true
systemctl set-default multi-user.target >/dev/null 2>&1 || true

# NetworkManager owns DNS and the network stack on the live medium.
for unit in iwd.service systemd-networkd.service systemd-resolved.service sshd.service; do
    systemctl disable "${unit}" >/dev/null 2>&1 || true
done
rm -f /etc/systemd/system/multi-user.target.wants/iwd.service \
    /etc/systemd/system/multi-user.target.wants/systemd-networkd.service \
    /etc/systemd/system/multi-user.target.wants/systemd-resolved.service \
    /etc/systemd/system/multi-user.target.wants/sshd.service
rm -rf /etc/systemd/system/cloud-init.target.wants
if [[ -L /etc/resolv.conf || ! -e /etc/resolv.conf ]]; then
    rm -f /etc/resolv.conf
    printf 'nameserver 1.1.1.1\nnameserver 9.9.9.9\n' >/etc/resolv.conf
fi

archinum_step "Branding the live system"
printf 'archinum-live\n' >/etc/hostname
if ! grep -q '^archinum-live' /etc/hosts; then
    printf '127.0.1.1 archinum-live\n' >>/etc/hosts
fi
cat >/etc/os-release <<'EOF'
NAME="Archinum"
PRETTY_NAME="Archinum Live"
ID=archinum
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="38;2;92;200;255"
HOME_URL="https://archinum.dev/"
DOCUMENTATION_URL="https://archinum.dev/docs/"
SUPPORT_URL="https://github.com/archinum/archinum/issues"
BUG_REPORT_URL="https://github.com/archinum/archinum/issues"
LOGO=archlinux-logo
EOF

cat >/etc/motd <<'EOF'
Archinum Live

  Super + Return        terminal
  Super + Alt + Space   control menu
  Super + K             keybindings
  archinum-install-disk install to disk

Network: nmtui
Installer: archinum-install-disk
EOF

# Clean one-shot state that must be regenerated on first boot.
rm -f /etc/machine-id
printf 'uninitialized\n' >/etc/machine-id
rm -rf /home/archinum/.cache/*
rm -f /var/lib/systemd/random-seed

archinum_ok "Live ISO customization complete"
