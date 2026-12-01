#!/usr/bin/env bash
# install.sh — prerequisites + Nemo script installer
# Project: convert-aac-to-flac-for-linux
# Author:  Dustin Olympia (https://github.com/dustinolympia)
# Repo:    https://github.com/dustinolympia/convert-aac-to-flac-for-linux
#
# What this does:
#   1. Detects your package manager (apt / dnf / pacman / zypper / apk)
#   2. Installs ffmpeg (+ ffprobe) and Nemo if missing
#   3. Copies ALL three converter scripts into ~/.local/share/nemo/scripts
#   4. Makes them executable and restarts Nemo

set -euo pipefail

# 1. List all your scripts here:
SCRIPTS=("11convert.sh" "11convertbatch.sh" "convert-resolve.sh")

# Get the folder where install.sh is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NEMO_SCRIPTS_DIR="${HOME}/.local/share/nemo/scripts"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { printf "${GREEN}[INFO]${NC}  %s\n" "$*"; }
warn()  { printf "${YELLOW}[WARN]${NC}  %s\n" "$*"; }
die()   { printf "${RED}[ERROR]${NC} %s\n" "$*" >&2; exit 1; }

# ---------- sanity checks ----------
[[ "${EUID}" -eq 0 ]] && die "Do NOT run this installer with sudo. It installs per-user files in \$HOME."

# Verify all scripts exist before doing anything
for script in "${SCRIPTS[@]}"; do
    [[ -f "${SCRIPT_DIR}/${script}" ]] || die "Cannot find ${script} next to install.sh. Make sure all files are in the same folder."
done

# ---------- detect package manager ----------
PKG_MGR=""
if   command -v apt-get >/dev/null 2>&1; then PKG_MGR="apt"
elif command -v dnf     >/dev/null 2>&1; then PKG_MGR="dnf"
elif command -v pacman  >/dev/null 2>&1; then PKG_MGR="pacman"
elif command -v zypper  >/dev/null 2>&1; then PKG_MGR="zypper"
elif command -v apk     >/dev/null 2>&1; then PKG_MGR="apk"
else
    die "No supported package manager found (apt, dnf, pacman, zypper, apk). Install ffmpeg manually and re-run."
fi

info "Detected package manager: ${PKG_MGR}"

# ---------- sudo helper ----------
SUDO=""
if [[ "${EUID}" -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    else
        die "sudo is not installed. Re-run as root or install sudo."
    fi
fi

install_pkgs() {
    case "${PKG_MGR}" in
        apt)
            ${SUDO} apt-get update -qq
            ${SUDO} DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
            ;;
        dnf)    ${SUDO} dnf install -y "$@" ;;
        pacman) ${SUDO} pacman -S --needed --noconfirm "$@" ;;
        zypper) ${SUDO} zypper --non-interactive install "$@" ;;
        apk)    ${SUDO} apk add "$@" ;;
    esac
}

# ---------- 1. ffmpeg / ffprobe ----------
if command -v ffmpeg >/dev/null 2>&1 && command -v ffprobe >/dev/null 2>&1; then
    info "ffmpeg and ffprobe already installed — skipping."
else
    info "Installing ffmpeg..."
    install_pkgs ffmpeg
fi

# ---------- 2. Nemo ----------
if command -v nemo >/dev/null 2>&1; then
    info "Nemo already installed — skipping."
else
    warn "Nemo is not installed. Installing it (this may pull Cinnamon dependencies)."
    case "${PKG_MGR}" in
        apt)    install_pkgs nemo ;;
        dnf)    install_pkgs nemo ;;
        pacman) install_pkgs nemo ;;
        zypper) install_pkgs nemo ;;
        apk)    install_pkgs nemo ;;
    esac
fi

# ---------- 3. install the converters ----------
info "Creating ${NEMO_SCRIPTS_DIR}..."
mkdir -p "${NEMO_SCRIPTS_DIR}"

for script in "${SCRIPTS[@]}"; do
    DEST="${NEMO_SCRIPTS_DIR}/${script}"
    info "Copying ${script} → ${DEST}"
    cp -f "${SCRIPT_DIR}/${script}" "${DEST}"
    chmod 0755 "${DEST}"
done

# ---------- 4. restart Nemo ----------
if pgrep -x nemo >/dev/null 2>&1; then
    info "Restarting Nemo so it picks up the new scripts..."
    nemo -q >/dev/null 2>&1 || true
fi

info "Done! Right-click a video in Nemo → Scripts to see your 3 converters."
