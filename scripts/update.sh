#!/usr/bin/env bash
# update.sh — Update DayZ server binaries and optionally sync Workshop mods.
#
# Usage:
#   ./update.sh                    # update server only
#   ./update.sh --mods             # update server + all configured mods
#
# Environment variables:
#   STEAM_USERNAME   Steam account username (required for mod downloads)
#   STEAM_PASSWORD   Steam account password (required for mod downloads)
#   MOD_IDS          Space-separated Workshop mod IDs to download/update
#   SERVER_DIR       Server install directory (default: ~/dayz)
#   MODS_DIR         Mod symlink directory (default: ~/mods)
#   MOD_NAMES        Space-separated mod names matching MOD_IDS order (e.g. "@CF @CodeLock")

set -euo pipefail

SERVER_DIR="${SERVER_DIR:-${HOME}/dayz}"
MODS_DIR="${MODS_DIR:-${HOME}/mods}"
WORKSHOP_DIR="${HOME}/.steam/SteamApps/workshop/content/221100"

APPID_SERVER="223350"
APPID_GAME="221100"

UPDATE_MODS=0
if [[ "${1:-}" == "--mods" ]]; then
    UPDATE_MODS=1
fi

log() { echo "[update] $*"; }

# ── server update ────────────────────────────────────────────────────────────
log "Updating DayZ Dedicated Server (AppID ${APPID_SERVER})..."
steamcmd \
    +force_install_dir "${SERVER_DIR}" \
    +login anonymous \
    +app_update "${APPID_SERVER}" validate \
    +quit
log "Server update complete."

# ── mod update ────────────────────────────────────────────────────────────────
if [[ "${UPDATE_MODS}" == "1" ]]; then
    if [[ -z "${MOD_IDS:-}" ]]; then
        log "No MOD_IDS set, skipping mod downloads."
        exit 0
    fi

    if [[ -z "${STEAM_USERNAME:-}" ]] || [[ -z "${STEAM_PASSWORD:-}" ]]; then
        log "ERROR: STEAM_USERNAME and STEAM_PASSWORD required for mod downloads."
        exit 1
    fi

    # Build steamcmd workshop_download_item arguments
    WORKSHOP_ARGS=()
    for mod_id in ${MOD_IDS}; do
        WORKSHOP_ARGS+=("+workshop_download_item ${APPID_GAME} ${mod_id}")
    done

    log "Downloading/updating ${#WORKSHOP_ARGS[@]} mod(s)..."
    steamcmd \
        +force_install_dir "${SERVER_DIR}" \
        +login "${STEAM_USERNAME}" "${STEAM_PASSWORD}" \
        ${WORKSHOP_ARGS[@]} \
        +quit

    log "Workshop downloads complete."

    # ── symlink mods into server directory ────────────────────────────────────
    mkdir -p "${MODS_DIR}"

    MOD_IDS_ARR=(${MOD_IDS})
    MOD_NAMES_ARR=(${MOD_NAMES:-})

    for i in "${!MOD_IDS_ARR[@]}"; do
        mod_id="${MOD_IDS_ARR[$i]}"
        mod_src="${WORKSHOP_DIR}/${mod_id}"

        if [[ ! -d "${mod_src}" ]]; then
            log "WARNING: Mod ${mod_id} not found at ${mod_src}, skipping."
            continue
        fi

        # Use provided name or derive from index
        if [[ -n "${MOD_NAMES_ARR[${i}]:-}" ]]; then
            mod_name="${MOD_NAMES_ARR[$i]}"
        else
            mod_name="@mod_${mod_id}"
        fi

        mod_dst="${MODS_DIR}/${mod_name}"
        ln -sfn "${mod_src}" "${mod_dst}"
        log "Linked ${mod_id} -> ${mod_dst}"

        # Also symlink into server dir so relative -mod= paths work
        ln -sfn "${mod_src}" "${SERVER_DIR}/${mod_name}"
    done

    log "Mod symlinks updated."
fi
