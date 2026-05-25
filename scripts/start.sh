#!/usr/bin/env bash
# start.sh — DayZ server entrypoint
# Runs update then launches the server. Set SKIP_UPDATE=1 to skip SteamCMD on boot.

set -euo pipefail

SERVER_DIR="${HOME}/dayz"
PROFILE_DIR="${HOME}/profile"
BATTLEYE_DIR="${HOME}/battleye"
CONFIG_FILE="${HOME}/serverDZ.cfg"

# ── defaults ────────────────────────────────────────────────────────────────
PORT="${PORT:-2302}"
CPU_COUNT="${CPU_COUNT:-$(nproc)}"
SKIP_UPDATE="${SKIP_UPDATE:-0}"
MOD_LIST="${MOD_LIST:-}"   # semicolon-separated: @CF;@VanillaPlusPlusMap
SERVER_MOD_LIST="${SERVER_MOD_LIST:-}"

log() { echo "[dayz] $*"; }

# ── update ──────────────────────────────────────────────────────────────────
if [[ "${SKIP_UPDATE}" != "1" ]]; then
    log "Running server update via SteamCMD..."
    bash "${HOME}/update.sh"
fi

# ── battleye symlinks ────────────────────────────────────────────────────────
log "Setting up BattlEye..."
mkdir -p "${BATTLEYE_DIR}"
for f in beserver_x64.dll beserver_x64.so; do
    src="${SERVER_DIR}/battleye/${f}"
    dst="${BATTLEYE_DIR}/${f}"
    if [[ -f "${src}" ]] && [[ ! -e "${dst}" ]]; then
        ln -sf "${src}" "${dst}"
        log "Linked ${f} -> ${dst}"
    fi
done

# ── write BattlEye config if not present ────────────────────────────────────
BECFG="${BATTLEYE_DIR}/BEServer.cfg"
if [[ ! -f "${BECFG}" ]]; then
    log "Writing default BEServer.cfg..."
    cat > "${BECFG}" <<EOF
RConPassword ${RCON_PASSWORD:-changeme}
RConPort ${RCON_PORT:-2310}
MaxPing 200
EOF
fi

# ── default serverDZ.cfg if not provided ───────────────────────────────────
if [[ ! -f "${CONFIG_FILE}" ]]; then
    log "No serverDZ.cfg found, copying example..."
    if [[ -f "${HOME}/serverDZ.cfg.example" ]]; then
        cp "${HOME}/serverDZ.cfg.example" "${CONFIG_FILE}"
    else
        log "WARNING: No config found at ${CONFIG_FILE}. Server may fail to start."
    fi
fi

# ── build launch arguments ──────────────────────────────────────────────────
ARGS=(
    "-config=${CONFIG_FILE}"
    "-port=${PORT}"
    "-cpuCount=${CPU_COUNT}"
    "-profiles=${PROFILE_DIR}"
    "-BEpath=${BATTLEYE_DIR}"
    "-adminlog"
    "-netlog"
    "--dologs"
    "--freezeCheck"
)

if [[ -n "${MOD_LIST}" ]]; then
    ARGS+=("-mod=${MOD_LIST}")
fi

if [[ -n "${SERVER_MOD_LIST}" ]]; then
    ARGS+=("-servermod=${SERVER_MOD_LIST}")
fi

# ── launch ──────────────────────────────────────────────────────────────────
log "Starting DayZ server on port ${PORT} with ${CPU_COUNT} CPU threads..."
log "Mods: ${MOD_LIST:-none}"
log "Server mods: ${SERVER_MOD_LIST:-none}"

mkdir -p "${PROFILE_DIR}"

cd "${SERVER_DIR}"
exec "${SERVER_DIR}/DayZServer" "${ARGS[@]}"
