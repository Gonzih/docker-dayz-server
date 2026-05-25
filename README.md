# docker-dayz-server

Production-ready Docker recipe for running a **DayZ dedicated server** on Linux. Handles server install, updates, Workshop mod management, BattlEye, and automated operations.

> Analogous to [gonzih/docker-cs2-server](https://github.com/gonzih/docker-cs2-server) — same author, same philosophy: keep it simple and operational.

---

## Quickstart

### 1. Clone & configure

```bash
git clone https://github.com/Gonzih/docker-dayz-server.git
cd docker-dayz-server

# Create your server config from the example
cp serverDZ.cfg.example serverDZ.cfg
# Edit serverDZ.cfg: set hostname, passwordAdmin, maxPlayers, etc.
```

### 2. Create a `.env` file

```bash
cat > .env <<'EOF'
PORT=2302
CPU_COUNT=4
SKIP_UPDATE=0

# Mods (semicolon-separated folder names): leave empty for vanilla
MOD_LIST=
SERVER_MOD_LIST=

# Steam credentials (only needed for Workshop mod downloads)
STEAM_USERNAME=
STEAM_PASSWORD=

# Workshop mod IDs to download (space-separated)
MOD_IDS=
# Matching folder names (space-separated, same order as MOD_IDS)
MOD_NAMES=

# BattlEye RCON
RCON_PASSWORD=changeme
RCON_PORT=2310
EOF
```

### 3. Start the server

```bash
docker compose up -d
docker compose logs -f
```

The first start downloads ~2 GB of server files via SteamCMD. Subsequent starts reuse the `dayz-server` volume and only download updates.

---

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PORT` | `2302` | Primary UDP game port. Ports `PORT` through `PORT+3` must all be open. |
| `CPU_COUNT` | `4` | Worker thread count. Don't exceed physical core count. |
| `SKIP_UPDATE` | `0` | Set to `1` to skip SteamCMD on container start (faster restart). |
| `MOD_LIST` | _(empty)_ | Semicolon-separated mod folders to load: `@CF;@CodeLock` |
| `SERVER_MOD_LIST` | _(empty)_ | Server-only mods (not required client-side). |
| `STEAM_USERNAME` | _(empty)_ | Steam account username for Workshop downloads. |
| `STEAM_PASSWORD` | _(empty)_ | Steam account password. Use a dedicated account; disable Steam Guard. |
| `MOD_IDS` | _(empty)_ | Space-separated Workshop mod IDs to download. |
| `MOD_NAMES` | _(empty)_ | Space-separated mod folder names matching `MOD_IDS` order. |
| `RCON_PASSWORD` | `changeme` | BattlEye RCON password. |
| `RCON_PORT` | `2310` | BattlEye RCON TCP port. |

---

## Required Ports

All four UDP ports must be open in your firewall/NAT:

| Port | Protocol | Purpose |
|------|----------|---------|
| `PORT` (2302) | UDP | Primary game port |
| `PORT+1` (2303) | UDP | Steam query port |
| `PORT+2` (2304) | UDP | (internal) |
| `PORT+3` (2305) | UDP | BattlEye |
| 8766 | UDP | Steam VAC/master |
| 27016 | UDP | Steam GameServer |
| 2310 | TCP | RCON (keep behind firewall unless needed externally) |

**Multi-server hosts**: offset each server by at least 4 ports (2302, 2306, 2310...).

---

## Workshop Mods

### Setup

Mod downloads require a Steam account that **owns DayZ** (`221100`). Create a dedicated Steam account for this purpose and **disable Steam Guard** (or configure a shared secret).

```bash
# In .env:
STEAM_USERNAME=mysteambot
STEAM_PASSWORD=hunter2
MOD_IDS=1559212036 1646187754    # CF and CodeLock
MOD_NAMES=@CF @CodeLock
MOD_LIST=@CF;@CodeLock
```

### Downloading mods

```bash
# Download/update mods (uses update.sh --mods inside container)
docker compose exec dayz bash /home/steam/update.sh --mods
```

### Common mods

| Mod | Workshop ID | Notes |
|-----|-------------|-------|
| Community Framework (CF) | `1559212036` | Required by many mods |
| CodeLock | `1646187754` | Combination locks |
| VanillaPlusPlusMap | `1994035799` | Enhanced in-game map |
| DayZ-Dog | `1872547170` | Tameable dogs |
| MMG Base Storage | `2290677281` | Additional storage items |
| BuilderItems | `1832448183` | Extra building materials |

---

## Server Configuration

Edit `serverDZ.cfg` (bind-mounted into the container as read-only). Full field reference is in `serverDZ.cfg.example`.

### Key settings to change before going live

```
hostname = "Your Server Name Here";
passwordAdmin = "strong_password";     // Required for remote admin
maxPlayers = 60;                       // Match your hardware capacity
```

### Maps

| Template | Map |
|----------|-----|
| `dayzOffline.chernarusplus` | Chernarus (default, ~225 km²) |
| `dayzOffline.enoch` | Livonia (requires DLC) |
| Custom modded maps | Load the map mod and use its template name |

---

## Operational Scripts

### `scripts/start.sh`
Container entrypoint. Runs update, sets up BattlEye symlinks, then launches `DayZServer`.

### `scripts/update.sh`
Update server binaries and/or Workshop mods.

```bash
# Update server only (called automatically on start unless SKIP_UPDATE=1)
docker compose exec dayz bash /home/steam/update.sh

# Update server + all configured mods
docker compose exec dayz bash /home/steam/update.sh --mods
```

### `scripts/wipe.sh`
Wipe player data and/or world state. **Server must be stopped first.**

```bash
# Stop server
docker compose stop dayz

# Full wipe (players + world — creates backup automatically)
docker compose run --rm dayz bash /home/steam/scripts/wipe.sh --full

# Wipe player characters only
docker compose run --rm dayz bash /home/steam/scripts/wipe.sh --players

# Wipe world objects only (keep player characters)
docker compose run --rm dayz bash /home/steam/scripts/wipe.sh --world

# Restart server
docker compose start dayz
```

Backups are written to `~/backups/` inside the container (persisted in `dayz-profile` volume).

---

## Persistence & Backups

### Volume layout

| Volume | Contents |
|--------|----------|
| `dayz-server` | Server binary (~2 GB, regenerated by SteamCMD) |
| `dayz-profile` | Player data, logs, server vars — **back this up** |
| `dayz-mods` | Workshop mod symlinks |
| `dayz-battleye` | BattlEye runtime and ban database |
| `dayz-steamcache` | SteamCMD download cache (speeds up updates) |

### Backup player data

```bash
# Backup profile volume to current directory
docker run --rm \
  -v dayz-profile:/data \
  -v "$(pwd)":/backup \
  alpine tar czf /backup/dayz-profile-$(date +%Y%m%d).tar.gz -C /data .
```

### Restore

```bash
docker run --rm \
  -v dayz-profile:/data \
  -v "$(pwd)":/backup \
  alpine sh -c "rm -rf /data/* && tar xzf /backup/dayz-profile-20240101.tar.gz -C /data"
```

---

## Agent Management Patterns

Automate operational tasks with cron or a process manager:

### Auto-restart on crash

`restart: unless-stopped` in `docker-compose.yml` handles this automatically.

### Daily mod update

```bash
# Add to crontab (runs daily at 06:00)
0 6 * * * docker compose exec -T dayz bash /home/steam/update.sh --mods >> /var/log/dayz-update.log 2>&1
```

### Scheduled wipe

```bash
# Weekly wipe (Sunday 03:00) — players only
0 3 * * 0 \
  docker compose stop dayz && \
  docker compose run --rm dayz bash /home/steam/scripts/wipe.sh --players && \
  docker compose start dayz
```

### Query player count (A2S)

The Steam A2S query protocol runs on `PORT+1` (default 2303/UDP):

```bash
# Using python3 + a2s library
pip install python-a2s
python3 -c "
import a2s
info = a2s.info(('your-server-ip', 2303))
print(f'Players: {info.player_count}/{info.max_players} — {info.server_name}')
"
```

### RCON commands

```bash
# Install a BattlEye RCON client (e.g., bercon)
bercon -a 127.0.0.1 -p 2310 -P "$RCON_PASSWORD" 'say -1 Server restarting in 5 minutes'
bercon -a 127.0.0.1 -p 2310 -P "$RCON_PASSWORD" '#shutdown'
```

---

## Troubleshooting

**Server not showing in browser**
- Verify all 4 UDP ports (2302–2305) are open and forwarded
- Check `dayz-profile` volume for RPT logs: `docker compose exec dayz ls /home/steam/profile/`

**BattlEye kicks all players**
- Check that `beserver_x64.so` exists in the battleye volume
- `docker compose exec dayz ls -la /home/steam/battleye/`

**Mods not loading**
- Confirm mod folders exist and are symlinked: `docker compose exec dayz ls /home/steam/dayz/@*`
- Verify `MOD_LIST` uses semicolons, not commas: `MOD_LIST=@CF;@CodeLock`

**Server exits immediately**
- Check profile RPT log for config errors: `docker compose exec dayz cat /home/steam/profile/*.RPT`
- Validate `serverDZ.cfg` syntax (missing semicolons are a common cause)

**Workshop download fails**
- Ensure Steam account owns DayZ (AppID 221100)
- Steam Guard must be disabled or a shared secret configured
- Try logging in once interactively to accept terms: `docker compose exec dayz steamcmd +login $STEAM_USERNAME`

---

## Building Locally

```bash
docker build -t dayz-server:local .
```

---

## Directory Structure

```
docker-dayz-server/
├── Dockerfile
├── docker-compose.yml
├── serverDZ.cfg.example    ← copy to serverDZ.cfg and customise
├── RESEARCH.md             ← comprehensive technical notes
├── scripts/
│   ├── start.sh            ← container entrypoint
│   ├── update.sh           ← SteamCMD update + mod sync
│   └── wipe.sh             ← data wipe utility
└── README.md
```
