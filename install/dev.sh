#!/usr/bin/env bash
#
# Archinum on-demand developer, editor, AI, and gaming environments.
#
# Nothing here is installed at boot. Each scope is a deliberate user action;
# Docker is installed with socket activation so its daemon is not resident.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "${SCRIPT_DIR}/lib.sh"

scope="dev"
setup_only=0
assume_yes=0

while (($#)); do
    case "$1" in
        --scope) scope=${2:?--scope needs a value}; shift 2 ;;
        --setup) setup_only=1; shift ;;
        --yes) assume_yes=1; shift ;;
        --help|-h)
            cat <<'EOF'
Usage: dev.sh [--scope dev|editor|ai|gaming|docker] [--setup] [--yes]

  --setup   Configure an already-installed scope without installing packages.
EOF
            exit 0
            ;;
        *) archinum_die "unknown option: $1" ;;
    esac
done

if ! archinum_arch_linux; then
    archinum_die "dev.sh must run on Arch Linux"
fi

if (( ! setup_only )); then
    case "${scope}" in
        dev)
            mapfile -t packages < <(archinum_packages_for dev | sort -u)
            archinum_step "Installing developer tools"
            pacman -S --needed --noconfirm "${packages[@]}"
            ;;
        editor)
            archinum_step "Installing editors"
            pacman -S --needed --noconfirm neovim helix zed code vim tree-sitter-cli
            ;;
        ai)
            archinum_step "Installing AI tooling"
            pacman -S --needed --noconfirm opencode ollama python python-pip ripgrep fd jq
            ;;
        gaming)
            archinum_step "Installing gaming stack (multilib)"
            "${SCRIPT_DIR}/packages.sh" --scope gaming --multilib --yes
            ;;
        docker)
            archinum_step "Installing Docker"
            pacman -S --needed --noconfirm docker docker-compose fuse-overlayfs
            ;;
        *)
            archinum_die "unknown scope '${scope}' (use dev, editor, ai, gaming, or docker)"
            ;;
    esac
    archinum_ok "${scope} packages installed"
fi

archinum_step "Configuring ${scope}"

if [[ ${scope} == "docker" || ${scope} == "dev" ]]; then
    if command -v systemctl >/dev/null 2>&1; then
        systemctl enable docker.socket >/dev/null 2>&1 || true
    fi
    if getent group docker >/dev/null 2>&1; then
        for candidate in "${SUDO_USER:-}" "${USER:-}"; do
            [[ -n ${candidate} && ${candidate} != root ]] || continue
            usermod -aG docker "${candidate}" >/dev/null 2>&1 || true
        done
    fi
    archinum_ok "docker.socket enabled; the daemon starts on first use"
fi

if [[ ${scope} == "ai" ]]; then
    install -d -m 0755 /etc/systemd/system/ollama.service.d
    cat >/etc/systemd/system/ollama.service.d/50-archinum.conf <<'EOF'
[Service]
# Keep a 6 GB desktop usable while a local model is loaded.
Nice=10
OOMPolicy=continue
Environment=OLLAMA_KEEP_ALIVE=5m
Environment=OLLAMA_MAX_LOADED_MODELS=1
EOF
    systemctl enable ollama.service >/dev/null 2>&1 || true
    archinum_ok "Ollama enabled with one resident model for a 6 GB machine"
fi

if [[ ${scope} == "editor" ]]; then
    archinum_log "Neovim, Helix, Zed, VS Code, and Vim are available"
    archinum_log "Set the default editor with: archinum editor <name>"
fi

if [[ ${scope} == "gaming" ]]; then
    archinum_log "Steam and 32-bit graphics drivers require a logout after first install"
fi

if (( assume_yes )); then
    export ARCHINUM_ASSUME_YES=1
fi

archinum_ok "${scope} environment ready"
