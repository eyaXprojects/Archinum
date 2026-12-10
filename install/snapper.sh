#!/usr/bin/env bash
#
# Archinum Btrfs snapshot policy.
#
# Creates/updates the snapper "root" configuration and enables timeline and
# cleanup timers. snap-pac is already configured by its package to make
# pre/post pacman snapshots. Non-Btrfs systems are left untouched.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "${SCRIPT_DIR}/lib.sh"

require_btrfs=0
check_only=0
for arg in "$@"; do
    case "${arg}" in
        --require) require_btrfs=1 ;;
        --check) check_only=1 ;;
        --help|-h)
            cat <<'EOF'
Usage: snapper.sh [--require] [--check]

  --require  Fail instead of skipping on a non-Btrfs root.
  --check    Report the current policy without changing anything.
EOF
            exit 0
            ;;
        *) archinum_die "unknown option: ${arg}" ;;
    esac
done

if ! archinum_arch_linux; then
    archinum_die "snapper.sh must run on Arch Linux"
fi

root_fstype="$(findmnt -n -o FSTYPE / 2>/dev/null || true)"
if [[ ${root_fstype} != "btrfs" ]]; then
    if (( require_btrfs )); then
        archinum_die "root filesystem is '${root_fstype}', not btrfs"
    fi
    archinum_warn "root filesystem is '${root_fstype}', not btrfs; snapshot policy skipped"
    exit 0
fi

if (( check_only )); then
    if [[ -f /etc/snapper/configs/root ]]; then
        archinum_ok "snapper root configuration present"
        snapper -c root list >/dev/null 2>&1 || archinum_warn "snapper could not list snapshots"
    else
        archinum_warn "snapper root configuration is missing"
    fi
    systemctl is-enabled snapper-timeline.timer >/dev/null 2>&1 && \
        archinum_ok "snapper-timeline.timer enabled" || \
        archinum_warn "snapper-timeline.timer is not enabled"
    systemctl is-enabled snapper-cleanup.timer >/dev/null 2>&1 && \
        archinum_ok "snapper-cleanup.timer enabled" || \
        archinum_warn "snapper-cleanup.timer is not enabled"
    exit 0
fi

if [[ ${EUID} -ne 0 ]]; then
    archinum_die "snapper.sh must run as root"
fi
archinum_require snapper

archinum_step "Configuring snapper on btrfs root"

if [[ ! -f /etc/snapper/configs/root ]]; then
    if ! snapper --config root create-config / >/dev/null 2>&1; then
        archinum_warn "snapper create-config failed; checking whether /.snapshots is usable"
    fi
fi

if [[ ! -f /etc/snapper/configs/root ]]; then
    archinum_die "could not create /etc/snapper/configs/root"
fi

set_config() {
    snapper --config root set-config "$1" >/dev/null
}

# Keep a small, useful history. A 6 GB laptop should not spend disk on months
# of hourly snapshots it will never inspect.
set_config "TIMELINE_CREATE=yes"
set_config "TIMELINE_CLEANUP=yes"
set_config "TIMELINE_LIMIT_HOURLY=5"
set_config "TIMELINE_LIMIT_DAILY=7"
set_config "TIMELINE_LIMIT_WEEKLY=4"
set_config "TIMELINE_LIMIT_MONTHLY=3"
set_config "TIMELINE_LIMIT_YEARLY=0"
set_config "NUMBER_CLEANUP=yes"
set_config "NUMBER_LIMIT=20"
set_config "NUMBER_LIMIT_IMPORTANT=10"
set_config "SPACE_LIMIT=0.3"
set_config "FREE_LIMIT=0.2"

systemctl enable snapper-timeline.timer >/dev/null 2>&1 || \
    archinum_warn "could not enable snapper-timeline.timer"
systemctl enable snapper-cleanup.timer >/dev/null 2>&1 || \
    archinum_warn "could not enable snapper-cleanup.timer"

# A snapshot of / must never recurse into itself through a nested mount.
if ! findmnt -n --target /.snapshots >/dev/null 2>&1; then
    archinum_warn " /.snapshots is not a separate mount; snapshots will live inside the root subvolume"
fi

archinum_ok "snapper policy installed (hourly 5, daily 7, weekly 4, monthly 3)"
