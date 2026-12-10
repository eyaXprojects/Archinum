#!/usr/bin/env bash
#
# Archinum Live boot automation.
#
# Supports the standard archiso `script=` kernel parameter. The desktop itself
# is started by the live user's bash_profile on tty1, not by this script.

set -u

script_cmdline() {
    local param
    for param in $(</proc/cmdline); do
        case "${param}" in
            script=*)
                printf '%s\n' "${param#*=}"
                return 0
                ;;
        esac
    done
    return 1
}

automated_script() {
    local script rt
    script="$(script_cmdline || true)"
    if [[ -z ${script} ]]; then
        return 0
    fi
    if [[ -x /tmp/startup_script ]]; then
        return 0
    fi

    rt=1
    if [[ ${script} =~ ^(http|https|ftp|tftp):// ]]; then
        printf '%s: downloading %s\n' "$0" "${script}"
        systemd-run --pty --quiet \
            -p Wants=network-online.target -p After=network-online.target \
            curl "${script}" --location --retry-connrefused --retry 10 --fail -s \
            -o /tmp/startup_script || rt=$?
    else
        cp -- "${script}" /tmp/startup_script && rt=0
    fi
    if [[ ${rt} -eq 0 ]]; then
        chmod +x /tmp/startup_script
        printf '%s: executing automated script\n' "$0"
        /tmp/startup_script
    else
        printf '%s: could not obtain %s\n' "$0" "${script}" >&2
    fi
}

if [[ $(tty) == "/dev/tty1" ]]; then
    automated_script
fi
