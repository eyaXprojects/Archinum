#!/usr/bin/env bash
#
# Archinum entry point.
#
#   ./install.sh                 Build dist/archinum-x86_64.iso (BIOS + UEFI).
#   ./install.sh --deploy        Apply Archinum to the running Arch system.
#   ./install.sh --check         Validate the repository without building.
#
# The ISO build uses archiso's supported rootless flow when run as a normal
# user and never prompts for a sudo password. Deployment requires root and
# re-executes itself through sudo when necessary.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=install/lib.sh
. "${SCRIPT_DIR}/install/lib.sh"

MODE="build"
ASSUME_YES=0
SKIP_PACKAGES=0
NO_INITRAMFS=0
KEEP_BUILD=0
AUTOLOGIN_USER="${ARCHINUM_AUTOLOGIN_USER:-}"

usage() {
    cat <<'EOF'
Archinum installer and ISO builder

Usage:
  ./install.sh [--check]
  ./install.sh [--keep-build] [--output DIR]
  sudo ./install.sh --deploy [--skip-packages] [--autologin-user USER]
  sudo ./install.sh --deploy --yes

Modes:
  (default)             Build a hybrid BIOS/UEFI ISO into ./dist.
  --deploy              Apply Archinum to the system at /.
  --check               Run repository, Lua, JSON, theme, and package checks.

Options:
  --output DIR          ISO output directory (default: ./dist).
  --keep-build          Keep the generated archiso profile and work tree.
  --skip-packages       Deploy: do not install packages.
  --no-initramfs        Deploy: do not rebuild initramfs images.
  --autologin-user U    Deploy: autologin user for tty1 Hyprland.
  --yes                 Deploy: assume yes for package operations.
  -h, --help            Show this help.

ISO build requirements: archiso 92 or newer on an Arch Linux host. Run as a
normal user for a rootless build; /tmp must not be used for the work tree.
EOF
}

while (($#)); do
    case "$1" in
        --deploy) MODE="deploy"; shift ;;
        --check) MODE="check"; shift ;;
        --keep-build) KEEP_BUILD=1; shift ;;
        --output) OUTPUT_DIR=${2:?--output needs a value}; shift 2 ;;
        --skip-packages) SKIP_PACKAGES=1; shift ;;
        --no-initramfs) NO_INITRAMFS=1; shift ;;
        --autologin-user) AUTOLOGIN_USER=${2:?--autologin-user needs a value}; shift 2 ;;
        --yes) ASSUME_YES=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) archinum_die "unknown option: $1 (try --help)" ;;
    esac
done

if (( ASSUME_YES )); then
    export ARCHINUM_ASSUME_YES=1
fi

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

shellcheck_bin() {
    if command -v shellcheck >/dev/null 2>&1; then
        command -v shellcheck
        return 0
    fi
    local candidate
    for candidate in /tmp/archinum-tools/shellcheck-v0.10.0/shellcheck \
        /usr/local/bin/shellcheck /usr/bin/shellcheck; do
        if [[ -x ${candidate} ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

validate_repo() {
    local failures=0
    local -a shell_files=() lua_files=() theme_files=(
        theme.conf shell.sh hyprland.lua waybar.css foot.ini fuzzel.ini
        mako.conf neovim.lua gtk.css
    )
    local file theme required missing

    archinum_step "Shell syntax"
    while IFS= read -r -d '' file; do
        shell_files+=("${file}")
    done < <(find "${SCRIPT_DIR}" -path "${SCRIPT_DIR}/build" -prune -o \
        -path "${SCRIPT_DIR}/dist" -prune -o \
        -type f \( -name '*.sh' -o -path "${SCRIPT_DIR}/bin/*" \) -print0)
    for file in "${shell_files[@]}"; do
        if ! bash -n "${file}"; then
            printf 'bash -n failed: %s\n' "${file}" >&2
            failures=$((failures + 1))
        fi
    done
    (( failures == 0 )) && archinum_ok "${#shell_files[@]} shell files parse"

    archinum_step "Executable bits"
    local -a must_exec=(
        "${SCRIPT_DIR}/install.sh"
        "${SCRIPT_DIR}/install/packages.sh"
        "${SCRIPT_DIR}/install/performance.sh"
        "${SCRIPT_DIR}/install/desktop.sh"
        "${SCRIPT_DIR}/install/dev.sh"
        "${SCRIPT_DIR}/install/snapper.sh"
        "${SCRIPT_DIR}/migrations/001-initial.sh"
        "${SCRIPT_DIR}/default/scripts/cpu-governor.sh"
        "${SCRIPT_DIR}/iso/airootfs/root/customize_airootfs.sh"
        "${SCRIPT_DIR}/iso/airootfs/root/.automated_script.sh"
    )
    while IFS= read -r -d '' file; do
        must_exec+=("${file}")
    done < <(find "${SCRIPT_DIR}/bin" -type f -print0)
    for file in "${must_exec[@]}"; do
        if [[ ! -x ${file} ]]; then
            printf 'not executable: %s\n' "${file}" >&2
            failures=$((failures + 1))
        fi
    done
    (( failures == 0 )) && archinum_ok "required scripts are executable"

    archinum_step "Lua syntax"
    if command -v luac >/dev/null 2>&1; then
        while IFS= read -r -d '' file; do
            lua_files+=("${file}")
        done < <(find "${SCRIPT_DIR}/default" "${SCRIPT_DIR}/themes" \
            -type f -name '*.lua' -print0)
        for file in "${lua_files[@]}"; do
            if ! luac -p "${file}" >/dev/null; then
                printf 'luac failed: %s\n' "${file}" >&2
                failures=$((failures + 1))
            fi
        done
        (( failures == 0 )) && archinum_ok "${#lua_files[@]} Lua files parse"
    else
        archinum_warn "luac is not installed; skipping Lua syntax checks"
    fi

    archinum_step "Waybar JSON"
    if command -v python3 >/dev/null 2>&1; then
        if python3 -m json.tool "${SCRIPT_DIR}/default/waybar/config.jsonc" >/dev/null; then
            archinum_ok "default/waybar/config.jsonc is valid JSON"
        else
            failures=$((failures + 1))
        fi
    else
        archinum_warn "python3 is not installed; skipping Waybar JSON check"
    fi

    archinum_step "Bundled themes"
    for theme in "${SCRIPT_DIR}/themes"/*; do
        [[ -d ${theme} ]] || continue
        missing=0
        for required in "${theme_files[@]}"; do
            if [[ ! -s ${theme}/${required} ]]; then
                printf 'theme %s is missing %s\n' "$(basename "${theme}")" "${required}" >&2
                missing=1
                failures=$((failures + 1))
            fi
        done
        (( missing == 0 )) && archinum_ok "theme $(basename "${theme}") is complete"
    done

    archinum_step "ShellCheck"
    if shellcheck_bin >/dev/null 2>&1; then
        local sc
        sc="$(shellcheck_bin)"
        local -a sc_files=()
        for file in "${shell_files[@]}"; do
            case "${file}" in
                */default/*) continue ;; # sourced fragments, not standalone scripts
                *) sc_files+=("${file}") ;;
            esac
        done
        if "${sc}" -x -S warning "${sc_files[@]}"; then
            archinum_ok "ShellCheck passed"
        else
            failures=$((failures + 1))
        fi
    else
        archinum_warn "shellcheck is not installed; skipping static analysis"
    fi

    archinum_step "Package availability"
    local pkg_total=0
    while IFS= read -r pkg; do
        [[ -n ${pkg} ]] || continue
        pkg_total=$((pkg_total + 1))
        if ! pacman -Si "${pkg}" >/dev/null 2>&1; then
            printf 'package not available: %s\n' "${pkg}" >&2
            failures=$((failures + 1))
        fi
    done <"${SCRIPT_DIR}/iso/packages.x86_64"
    (( failures == 0 )) && archinum_ok "${pkg_total} ISO packages are available"

    if (( failures > 0 )); then
        archinum_die "validation failed with ${failures} problem(s)"
    fi
    archinum_ok "repository validation passed"
}

# ---------------------------------------------------------------------------
# Deploy
# ---------------------------------------------------------------------------

install_system_tree() {
    local source=$1 dest=/usr/share/archinum staging backup
    if [[ -d ${dest} && "$(realpath "${source}")" == "$(realpath "${dest}")" ]]; then
        archinum_ok "repository already lives at ${dest}"
        return 0
    fi
    staging="$(mktemp -d /usr/share/.archinum.XXXXXX)"
    (
        cd "${source}"
        tar -cf - --exclude=./build --exclude=./dist --exclude=./.git .
    ) | tar -C "${staging}" -xf -
    chmod 0755 "${staging}"
    if [[ -e ${dest} ]]; then
        backup="${dest}.previous"
        rm -rf -- "${backup}"
        mv -- "${dest}" "${backup}"
    else
        backup=""
    fi
    mv -- "${staging}" "${dest}"
    if [[ -n ${backup} ]]; then
        rm -rf -- "${backup}"
    fi
    chown -R root:root "${dest}"
    archinum_ok "system defaults installed at ${dest}"
}

run_migrations() {
    local data=$1 marker_dir=/var/lib/archinum/migrations
    local file name
    install -d -m 0755 "${marker_dir}"
    while IFS= read -r -d '' file; do
        name="$(basename "${file}")"
        if [[ -e ${marker_dir}/${name} ]]; then
            continue
        fi
        archinum_log "running migration ${name}"
        if "${file}"; then
            : >"${marker_dir}/${name}"
        else
            archinum_die "migration failed: ${name}"
        fi
    done < <(find "${data}/migrations" -maxdepth 1 -type f -name '*.sh' -print0 | sort -z)
}

deploy_system() {
    if [[ ${EUID} -ne 0 ]]; then
        if ! command -v sudo >/dev/null 2>&1; then
            archinum_die "deployment requires root or sudo"
        fi
        local -a reexec=(--deploy)
        (( SKIP_PACKAGES )) && reexec+=(--skip-packages)
        (( NO_INITRAMFS )) && reexec+=(--no-initramfs)
        (( ASSUME_YES )) && reexec+=(--yes)
        [[ -n ${AUTOLOGIN_USER} ]] && reexec+=(--autologin-user "${AUTOLOGIN_USER}")
        archinum_log "re-executing deployment through sudo"
        exec sudo -- "${BASH_SOURCE[0]}" "${reexec[@]}"
    fi

    if ! archinum_arch_linux; then
        archinum_die "deployment is supported on Arch Linux only"
    fi

    archinum_step "Installing system defaults"
    install_system_tree "${SCRIPT_DIR}"
    ARCHINUM_DATA_DIR=/usr/share/archinum
    export ARCHINUM_DATA_DIR

    archinum_step "Installing commands"
    local command
    for command in archinum archinum-gpu-detect archinum-keys archinum-install-disk \
        archinum-session archinum-battery-low archinum-chromium; do
        archinum_link_command "${command}" "/usr/share/archinum/bin/${command}"
    done
    archinum_link_command chromium /usr/share/archinum/bin/archinum-chromium
    archinum_ok "commands linked in /usr/local/bin"

    if (( ! SKIP_PACKAGES )); then
        archinum_step "Installing the Archinum package set"
        archinum_as_root env ARCHINUM_ASSUME_YES="${ARCHINUM_ASSUME_YES:-0}" \
            /usr/share/archinum/install/packages.sh --scope target --yes
    else
        archinum_warn "package installation skipped"
    fi

    archinum_step "Applying performance policy"
    ARCHINUM_DATA_DIR=/usr/share/archinum /usr/share/archinum/install/performance.sh

    archinum_step "Applying desktop integration"
    local -a desktop_args=(--autologin-user "${AUTOLOGIN_USER}")
    if [[ -z ${AUTOLOGIN_USER} ]]; then
        desktop_args=(--no-autologin)
    fi
    ARCHINUM_AUTOLOGIN_USER="${AUTOLOGIN_USER}" \
        /usr/share/archinum/install/desktop.sh "${desktop_args[@]}"

    archinum_step "Configuring developer environment"
    ARCHINUM_DATA_DIR=/usr/share/archinum /usr/share/archinum/install/dev.sh --scope dev --setup || \
        archinum_warn "developer setup was incomplete"

    archinum_step "Configuring snapshots"
    ARCHINUM_DATA_DIR=/usr/share/archinum /usr/share/archinum/install/snapper.sh || \
        archinum_warn "snapshot policy was skipped"

    archinum_step "Running migrations"
    run_migrations /usr/share/archinum

    if (( ! NO_INITRAMFS )); then
        archinum_step "Rebuilding initramfs"
        if command -v mkinitcpio >/dev/null 2>&1; then
            mkinitcpio -P || archinum_warn "mkinitcpio reported a problem"
        else
            archinum_warn "mkinitcpio is not installed; initramfs not rebuilt"
        fi
    fi

    if command -v systemctl >/dev/null 2>&1; then
        systemctl daemon-reload >/dev/null 2>&1 || true
        systemctl enable NetworkManager.service >/dev/null 2>&1 || true
        systemctl enable bluetooth.service >/dev/null 2>&1 || true
    fi

    archinum_ok "Archinum deployed to /"
    archinum_log "Log out and back in (or reboot) to start the tuned desktop"
}

# ---------------------------------------------------------------------------
# ISO build
# ---------------------------------------------------------------------------

ensure_build_tools() {
    local missing=0
    for tool in mkarchiso pacman tar; do
        command -v "${tool}" >/dev/null 2>&1 || missing=1
    done
    if (( missing )); then
        archinum_die "mkarchiso is missing; install it with: sudo pacman -S --needed archiso"
    fi
    if [[ ! -d /usr/share/archiso/configs/releng ]]; then
        archinum_die "the archiso releng profile is missing; reinstall archiso"
    fi
}

configure_profile() {
    local profile=$1 releng=/usr/share/archiso/configs/releng
    local repo=$2

    rm -rf -- "${profile}"
    install -d -m 0755 "${profile}"
    cp -a "${releng}/." "${profile}/"
    cp -a "${SCRIPT_DIR}/iso/." "${profile}/"

    # Brand both boot loaders and provide a second kernel entry.
    rm -f -- "${profile}"/efiboot/loader/entries/*.conf
    cp -a "${SCRIPT_DIR}/iso/efiboot/loader/entries/." \
        "${profile}/efiboot/loader/entries/"
    cp -a "${SCRIPT_DIR}/iso/efiboot/loader/loader.conf" \
        "${profile}/efiboot/loader/loader.conf"

    # Releng enables services that conflict with NetworkManager and with the
    # Archinum live session. Keep the rescue-friendly ones only.
    local unit
    for unit in iwd.service systemd-networkd.service systemd-resolved.service sshd.service; do
        rm -f -- "${profile}/airootfs/etc/systemd/system/"*".wants/${unit}"
    done
    rm -rf -- "${profile}/airootfs/etc/systemd/system/cloud-init.target.wants"
    # releng autologins root on tty1. Its drop-in sorts after ours and would
    # win, leaving the live medium on a root zsh prompt instead of Hyprland.
    rm -f -- "${profile}/airootfs/etc/systemd/system/getty@tty1.service.d/autologin.conf"
    rm -f -- "${profile}/airootfs/etc/resolv.conf"
    rm -f -- "${profile}/airootfs/etc/systemd/system-generators/systemd-gpt-auto-generator"

    # Copy the repository into the live filesystem.
    install -d -m 0755 "${profile}/airootfs/usr/share/archinum"
    (
        cd "${repo}"
        tar -cf - --exclude=./build --exclude=./dist --exclude=./.git .
    ) | tar -C "${profile}/airootfs/usr/share/archinum" -xf -

    install -d -m 0755 "${profile}/airootfs/usr/local/bin"
    for unit in archinum archinum-gpu-detect archinum-keys archinum-install-disk \
        archinum-session archinum-battery-low archinum-chromium; do
        ln -sfn "/usr/share/archinum/bin/${unit}" \
            "${profile}/airootfs/usr/local/bin/${unit}"
    done
    ln -sfn /usr/share/archinum/bin/archinum-chromium \
        "${profile}/airootfs/usr/local/bin/chromium"

    chmod 0755 "${profile}/airootfs/root/customize_airootfs.sh" \
        "${profile}/airootfs/root/.automated_script.sh"
    find "${profile}/airootfs/usr/share/archinum" -type f \
        \( -name '*.sh' -o -path '*/bin/*' \) -exec chmod 0755 {} +

    # Keep the pacman cache and build scratch space on the real disk. Rootless
    # archiso runs pacman inside a user namespace, where /var/cache is not
    # writable, and /tmp is a small tmpfs on the reference machine.
    install -d -m 0755 "${BUILD_DIR}/pacman-cache" "${BUILD_DIR}/tmp"
    if ! grep -q '^CacheDir' "${profile}/pacman.conf"; then
        sed -i "/^\[options\]/a CacheDir = ${BUILD_DIR}/pacman-cache" \
            "${profile}/pacman.conf"
    fi
    if ! grep -q '^DisableSandbox' "${profile}/pacman.conf"; then
        sed -i "/^\[options\]/a DisableSandbox" "${profile}/pacman.conf"
    fi

    # Pacman provider prompts cannot be answered with --noconfirm. The package
    # list names both providers explicitly; assert that here.
    if ! grep -qx 'iptables' "${profile}/packages.x86_64"; then
        archinum_die "iso/packages.x86_64 must name iptables explicitly"
    fi
    if ! grep -qx 'dhcpcd' "${profile}/packages.x86_64"; then
        archinum_die "iso/packages.x86_64 must name dhcpcd explicitly"
    fi
}

build_iso() {
    ensure_build_tools
    local output=${OUTPUT_DIR:-${SCRIPT_DIR}/dist}
    BUILD_DIR="${SCRIPT_DIR}/build"
    local profile="${BUILD_DIR}/profile"
    local work="${BUILD_DIR}/work"

    if [[ ${output} != /* ]]; then
        output="$(realpath -m -- "${output}")"
    fi
    install -d -m 0755 "${output}" "${BUILD_DIR}/pacman-cache" "${BUILD_DIR}/tmp"

    archinum_step "Preparing the Archinum ISO profile"
    configure_profile "${profile}" "${SCRIPT_DIR}"
    archinum_ok "releng profile overlaid with iso/ and the live repository"

    archinum_step "Building the Live ISO (this takes a while)"
    rm -f -- "${output}/archinum-x86_64.iso" "${output}/archinum-x86_64.iso.sha256"
    find "${output}" -maxdepth 1 -type f -name 'archinum-*-x86_64.iso' -delete
    local -a build_env=(TMPDIR="${BUILD_DIR}/tmp")
    if [[ ${EUID} -eq 0 ]]; then
        env "${build_env[@]}" mkarchiso -v -r -w "${work}" -o "${output}" "${profile}"
    else
        # archiso 92+ supports this unprivileged path. Do not consume an
        # interactive sudo prompt from a build command.
        env "${build_env[@]}" mkarchiso -v -r -w "${work}" -o "${output}" "${profile}"
    fi

    local built
    built="$(find "${output}" -maxdepth 1 -type f -name 'archinum-*-x86_64.iso' | sort | tail -n 1)"
    if [[ -z ${built} || ! -s ${built} ]]; then
        archinum_die "mkarchiso did not produce an ISO in ${output}"
    fi
    mv -- "${built}" "${output}/archinum-x86_64.iso"
    (
        cd "${output}"
        sha256sum archinum-x86_64.iso >archinum-x86_64.iso.sha256
    )
    archinum_ok "ISO: ${output}/archinum-x86_64.iso"
    archinum_ok "SHA-256: $(cut -d' ' -f1 "${output}/archinum-x86_64.iso.sha256")"

    if (( ! KEEP_BUILD )); then
        rm -rf -- "${profile}"
    else
        archinum_log "build profile kept at ${profile}"
    fi
}

case "${MODE}" in
    check)
        validate_repo
        ;;
    deploy)
        deploy_system
        ;;
    build)
        build_iso
        ;;
    *)
        archinum_die "internal error: unknown mode ${MODE}"
        ;;
esac
