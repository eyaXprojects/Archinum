#!/usr/bin/env bash
#
# Archinum performance subsystem.
#
# Applies the memory, I/O, CPU, and background-service policy that keeps a
# 6 GB / 2011-era machine responsive. Every action is idempotent: running this
# script repeatedly produces the same files and unit states.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "${SCRIPT_DIR}/lib.sh"

use_systemd=1
skip_enable=0
for arg in "$@"; do
    case "${arg}" in
        --no-systemd) use_systemd=0 ;;
        --no-enable) skip_enable=1 ;;
        --help|-h)
            cat <<'EOF'
Usage: performance.sh [--no-systemd] [--no-enable]

  --no-systemd  Write configuration only; do not call systemctl, sysctl, or udevadm.
  --no-enable   Do not enable services, but still reload running daemons where safe.
EOF
            exit 0
            ;;
        *) archinum_die "unknown option: ${arg}" ;;
    esac
done

if [[ ${EUID} -ne 0 ]]; then
    archinum_die "performance.sh must run as root (inside the ISO chroot or with sudo)"
fi

system_src="${ARCHINUM_DATA_DIR}/default/system"
[[ -d ${system_src} ]] || archinum_die "missing system defaults: ${system_src}"

install_tree() {
    local src=$1 dest=$2
    [[ -d ${src} ]] || return 0
    install -d -m 0755 "${dest}"
    while IFS= read -r -d '' file; do
        local rel=${file#"${src}"/}
        install -D -m 0644 "${file}" "${dest}/${rel}"
    done < <(find "${src}" -type f -print0)
}

systemd_live() {
    (( use_systemd )) || return 1
    [[ -d /run/systemd/system ]]
}

reload_systemd() {
    if systemd_live; then
        systemctl daemon-reload >/dev/null 2>&1 || true
    fi
}

enable_unit() {
    local unit=$1
    (( skip_enable )) && return 0
    if command -v systemctl >/dev/null 2>&1; then
        systemctl enable "${unit}" >/dev/null 2>&1 || \
            archinum_warn "could not enable ${unit}"
    fi
}

archinum_step "Installing performance configuration"
install_tree "${system_src}/etc" "/etc"
install -d -m 0755 /usr/local/lib/archinum
install -m 0755 "${ARCHINUM_DATA_DIR}/default/scripts/cpu-governor.sh" \
    /usr/local/lib/archinum/cpu-governor.sh
install -D -m 0644 "${ARCHINUM_DATA_DIR}/default/systemd/system/archinum-cpu-governor.service" \
    /etc/systemd/system/archinum-cpu-governor.service
archinum_ok "configuration written"

archinum_step "Enabling services"
if command -v systemctl >/dev/null 2>&1; then
    for unit in \
        earlyoom.service \
        irqbalance.service \
        ananicy-cpp.service \
        archinum-cpu-governor.service \
        fstrim.timer \
        paccache.timer; do
        enable_unit "${unit}"
    done
    # The drop-in above caps /tmp at 2 GiB, but tmp.mount must be wanted by the
    # boot transaction. Do not shadow a deliberately separate /tmp filesystem.
    tmp_fstype="$(findmnt -n -o FSTYPE /tmp 2>/dev/null || true)"
    if [[ -z ${tmp_fstype} || ${tmp_fstype} == tmpfs ]]; then
        enable_unit tmp.mount
    else
        archinum_warn "/tmp is ${tmp_fstype}; leaving tmp.mount disabled"
    fi
    # zram-generator is a generator; its unit instance cannot be enabled by
    # name before boot. The config file is sufficient.
    if systemd_live; then
        systemctl try-restart systemd-journald.service >/dev/null 2>&1 || true
        systemctl try-restart earlyoom.service >/dev/null 2>&1 || true
        systemctl try-restart irqbalance.service >/dev/null 2>&1 || true
        systemctl try-restart ananicy-cpp.service >/dev/null 2>&1 || true
        systemctl try-restart archinum-cpu-governor.service >/dev/null 2>&1 || true
    fi
    if (( ! skip_enable )); then
        # The competing userspace OOM killer is deliberately disabled.
        systemctl mask systemd-oomd.service >/dev/null 2>&1 || true
        systemctl disable --now systemd-oomd.service >/dev/null 2>&1 || true
    fi
fi
reload_systemd

archinum_step "Applying live kernel settings"
if systemd_live; then
    sysctl --system >/dev/null 2>&1 || archinum_warn "some sysctl keys were rejected by the kernel"
    if command -v udevadm >/dev/null 2>&1; then
        udevadm control --reload-rules >/dev/null 2>&1 || true
        udevadm trigger --subsystem-match=block >/dev/null 2>&1 || true
    fi
    if [[ -x /usr/local/lib/archinum/cpu-governor.sh ]]; then
        /usr/local/lib/archinum/cpu-governor.sh >/dev/null 2>&1 || \
            archinum_warn "CPU governor helper could not change every policy"
    fi
fi

archinum_ok "performance subsystem applied"
