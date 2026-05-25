#!/usr/bin/env bash
# wipe.sh — Wipe server data (player characters and/or world state).
#
# Usage:
#   ./wipe.sh --full        # Wipe players + world objects (complete wipe)
#   ./wipe.sh --players     # Wipe player characters only
#   ./wipe.sh --world       # Wipe world objects/loot only (keep players)
#
# WARNING: This is destructive. Run with the server stopped.
# Always take a backup before wiping.

set -euo pipefail

PROFILE_DIR="${PROFILE_DIR:-${HOME}/profile}"
STORAGE_DIR="${PROFILE_DIR}/storage_1"
BACKUP_DIR="${BACKUP_DIR:-${HOME}/backups}"

log()  { echo "[wipe] $*"; }
warn() { echo "[wipe] WARNING: $*"; }
err()  { echo "[wipe] ERROR: $*" >&2; exit 1; }

MODE="${1:-}"

if [[ -z "${MODE}" ]]; then
    echo "Usage: $0 --full | --players | --world"
    exit 1
fi

# ── safety check: server should not be running ──────────────────────────────
if pgrep -x DayZServer > /dev/null 2>&1; then
    err "DayZServer process is running. Stop the server before wiping."
fi

# ── backup first ─────────────────────────────────────────────────────────────
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
mkdir -p "${BACKUP_DIR}"

if [[ -d "${STORAGE_DIR}" ]]; then
    BACKUP_FILE="${BACKUP_DIR}/pre-wipe-${TIMESTAMP}.tar.gz"
    log "Creating backup: ${BACKUP_FILE}"
    tar czf "${BACKUP_FILE}" -C "${PROFILE_DIR}" storage_1/
    log "Backup created: ${BACKUP_FILE}"
else
    warn "No storage_1 directory found, nothing to backup."
fi

# ── perform wipe ─────────────────────────────────────────────────────────────
case "${MODE}" in
    --full)
        log "Performing FULL wipe (players + world)..."
        if [[ -d "${STORAGE_DIR}" ]]; then
            rm -rf "${STORAGE_DIR}"
            log "Removed ${STORAGE_DIR}"
        fi
        mkdir -p "${STORAGE_DIR}"
        log "Full wipe complete. Server will generate fresh state on next start."
        ;;

    --players)
        log "Performing player wipe (characters only)..."
        PLAYERS_DIR="${STORAGE_DIR}/players"
        if [[ -d "${PLAYERS_DIR}" ]]; then
            rm -rf "${PLAYERS_DIR}"
            log "Removed ${PLAYERS_DIR}"
        fi
        mkdir -p "${PLAYERS_DIR}"
        log "Player wipe complete."
        ;;

    --world)
        log "Performing world wipe (objects/loot, keeping players)..."
        if [[ -d "${STORAGE_DIR}" ]]; then
            # Remove everything except the players directory
            find "${STORAGE_DIR}" -mindepth 1 -maxdepth 1 \
                -not -name "players" \
                -exec rm -rf {} +
            log "World objects cleared."
        fi
        log "World wipe complete. Player characters preserved."
        ;;

    *)
        err "Unknown mode: ${MODE}. Use --full, --players, or --world."
        ;;
esac
