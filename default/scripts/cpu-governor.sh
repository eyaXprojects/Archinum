#!/usr/bin/env bash
# Archinum CPU governor helper.
#
# Runs at boot and on demand. Prefers schedutil on all cpufreq policies, which
# is the best general-purpose choice for older Intel/AMD CPUs: it responds
# quickly to interactive bursts without pinning clocks at maximum.

set -euo pipefail

preferred=${ARCHINUM_CPU_GOVERNOR:-schedutil}
fallbacks=(schedutil ondemand conservative powersave)
applied=0
skipped=0

log() {
    printf 'archinum-cpu-governor: %s\n' "$*"
}

set_governor() {
    local policy=$1 available=$2 governor=$3
    local file="${policy}/scaling_governor"
    local epb="${policy}/energy_performance_preference"

    if [[ ! -w ${file} ]]; then
        skipped=$((skipped + 1))
        return 0
    fi

    if [[ " ${available} " != *" ${governor} "* ]]; then
        return 1
    fi

    if ! printf '%s\n' "${governor}" >"${file}" 2>/dev/null; then
        return 1
    fi

    # Balanced energy preference complements schedutil; ignore kernels that do
    # not expose the interface.
    if [[ -w ${epb} ]]; then
        printf 'balance_performance\n' >"${epb}" 2>/dev/null || true
    fi

    applied=$((applied + 1))
    return 0
}

shopt -s nullglob
policies=(/sys/devices/system/cpu/cpufreq/policy*)

if ((${#policies[@]} == 0)); then
    log "no cpufreq policies exposed; leaving firmware defaults in place"
    exit 0
fi

for policy in "${policies[@]}"; do
    available="$(cat "${policy}/scaling_available_governors" 2>/dev/null || true)"
    [[ -n ${available} ]] || continue

    chosen=""
    for candidate in "${preferred}" "${fallbacks[@]}"; do
        if [[ " ${available} " == *" ${candidate} "* ]]; then
            chosen=${candidate}
            break
        fi
    done

    if [[ -z ${chosen} ]]; then
        log "no suitable governor for ${policy##*/} (available: ${available})"
        skipped=$((skipped + 1))
        continue
    fi

    if ! set_governor "${policy}" "${available}" "${chosen}"; then
        log "could not set ${chosen} on ${policy##*/}"
        skipped=$((skipped + 1))
    fi
done

log "governor applied to ${applied} policies; skipped ${skipped}"
