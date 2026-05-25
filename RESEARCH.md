# DayZ Dedicated Server — Research Notes

## 1. SteamCMD Installation

### AppIDs
| App | AppID | Login |
|-----|-------|-------|
| DayZ Dedicated Server (Linux tool) | `223350` | Anonymous |
| DayZ (game, required for Workshop) | `221100` | Authenticated (owns the game) |

### Install Command
```bash
steamcmd \
  +force_install_dir /home/steam/dayz \
  +login anonymous \
  +app_update 223350 validate \
  +quit
```

### Workshop Mod Download
Workshop mods require an authenticated Steam account that **owns DayZ (221100)**:
```bash
steamcmd \
  +force_install_dir /home/steam/dayz \
  +login <username> <password> \
  +workshop_download_item 221100 <mod_id> \
  +quit
```

Workshop files are placed in:
```
~/.steam/SteamApps/workshop/content/221100/<mod_id>/
```

### Notes
- The Linux dedicated server (`DayZServer` binary) has been in the stable branch since ~April 2023
- Anonymous login is sufficient for AppID 223350 (server tool)
- Steam Guard must be disabled or a shared secret used for fully automated mod updates
- `validate` flag on app_update checksums files and redownloads corrupted ones

---

## 2. DayZServer Binary

### Binary Location
```
/home/steam/dayz/DayZServer
```

### Full Launch Command
```bash
./DayZServer \
  -config=serverDZ.cfg \
  -port=2302 \
  -cpuCount=4 \
  -profiles=./profile \
  -BEpath=./battleye \
  -mod=@CF;@VanillaPlusPlusMap;@DayZCommunityFramework \
  -adminlog \
  -netlog \
  --dologs \
  --freezeCheck
```

### Launch Flags Reference
| Flag | Description |
|------|-------------|
| `-config=<path>` | Path to serverDZ.cfg |
| `-port=<N>` | Primary UDP game port (default: 2302) |
| `-cpuCount=<N>` | Thread count for worker threads |
| `-profiles=<path>` | Server profile directory (logs, player data) |
| `-BEpath=<path>` | BattlEye directory path |
| `-mod=<list>` | Semicolon-separated mod list (`@modname`) |
| `-servermod=<list>` | Server-side only mods (not required client-side) |
| `-adminlog` | Enable admin log |
| `-netlog` | Enable network log |
| `--dologs` | Write logs to disk |
| `--freezeCheck` | Enable freeze detection watchdog |
| `-limitFPS=<N>` | Cap server FPS (30–60 typical) |
| `-filePatching` | Allow runtime file patching (dev/modding use) |
| `-noBEac` | Disable BattlEye anti-cheat (testing only) |

---

## 3. Networking & Ports

| Port | Protocol | Purpose | Configurable |
|------|----------|---------|-------------|
| 2302 | UDP | Primary game port | Yes (`-port`) |
| 2303 | UDP | Steam query port (game+1) | Auto |
| 2304 | UDP | (game+2) | Auto |
| 2305 | UDP | BattlEye port (game+3) | Auto |
| 8766 | UDP | Steam VAC/master server | No |
| 27016 | UDP | Steam GameServer announce | No |
| 2310 | TCP | RCON (if configured) | Yes (`rconPort`) |

**Important**: All four consecutive UDP ports starting at the game port must be forwarded. If you run multiple servers on the same host, offset by at least 4 (e.g., 2302, 2306, 2310...).

### Firewall (iptables/ufw)
```bash
ufw allow 2302:2305/udp
ufw allow 8766/udp
ufw allow 27016/udp
ufw allow 2310/tcp  # RCON only if needed
```

---

## 4. BattlEye Anti-Cheat

BattlEye requires its runtime libraries to be present in the `-BEpath` directory:
- `beserver_x64.dll` (Windows-compatible stub)
- `beserver_x64.so` (Linux runtime)

These files ship with the server install in `dayz/battleye/`. The standard pattern is to symlink them:
```bash
mkdir -p ~/battleye
ln -sf ~/dayz/battleye/beserver_x64.dll ~/battleye/
ln -sf ~/dayz/battleye/beserver_x64.so ~/battleye/
```

BattlEye configuration lives at `-BEpath/BEServer.cfg`:
```
RConPassword YourRConPassword
RConPort 2310
MaxPing 200
```

---

## 5. serverDZ.cfg Format

The config is a structured text format (Bohemia's proprietary format, similar to SQF):

```
hostname = "My DayZ Server";
password = "";
passwordAdmin = "adminpassword";

maxPlayers = 60;
verifySignatures = 2;
forceSameBuild = 1;

disableVoN = 0;
vonCodecQuality = 20;

disable3rdPerson = 0;
disableCrosshair = 0;

serverTime = "SystemTime";
serverTimeAcceleration = 0;
serverNightTimeAcceleration = 1;

persistentTimeStamp = 0;

lightingConfig = 0;

class Missions
{
    class DayZ
    {
        template = "dayzOffline.chernarusplus";
    };
};
```

### Key Fields
| Field | Description |
|-------|-------------|
| `hostname` | Server name in browser |
| `password` | Join password (empty = public) |
| `passwordAdmin` | Remote admin password |
| `maxPlayers` | Slot limit (1–100) |
| `verifySignatures` | `2` = enforce signed mods |
| `forceSameBuild` | Reject clients with different game builds |
| `serverTime` | `"SystemTime"` or fixed `"YYYY/MM/DD/HH/MM"` |
| `serverTimeAcceleration` | Day time multiplier |
| `serverNightTimeAcceleration` | Night time multiplier |
| `lightingConfig` | `0` = default, `1` = brighter nights |
| `disable3rdPerson` | `1` = first-person only |
| `disableCrosshair` | `1` = hardcore mode |

### Mission Templates (Maps)
| Template | Map |
|----------|-----|
| `dayzOffline.chernarusplus` | Chernarus (default) |
| `dayzOffline.enoch` | Livonia (requires DLC) |
| `dayzOffline.deerisle` | Deer Isle (mod) |
| `dayzOffline.namalsk` | Namalsk (mod) |

---

## 6. Mods Workflow

### Download via SteamCMD
```bash
steamcmd \
  +login <username> <password> \
  +workshop_download_item 221100 <mod1_id> \
  +workshop_download_item 221100 <mod2_id> \
  +quit
```

### Symlink to Server Directory
SteamCMD downloads to: `~/.steam/SteamApps/workshop/content/221100/<mod_id>/`

Create symlink in server directory:
```bash
ln -sf ~/.steam/SteamApps/workshop/content/221100/<mod_id> ~/dayz/@ModName
```

### Launch with Mods
```bash
-mod=@CF;@VanillaPlusPlusMap;@DayZCommunityFramework
```

### Key Community Mods
| Mod | Workshop ID | Purpose |
|-----|-------------|---------|
| CF (Community Framework) | 1559212036 | Required dependency for many mods |
| CodeLock | 1646187754 | Combination locks |
| VanillaPlusPlusMap | 1994035799 | Enhanced map |
| Dayz-Dog | 1872547170 | Tameable dogs |
| MMG-BaseStorage | 2290677681 | Extended storage |
| BuilderItems | 1832448183 | Extra building items |

### Mod Update Pattern
```bash
# Re-download each mod (steamcmd will only download changed files)
for mod_id in $MOD_IDS; do
  steamcmd +login $USER $PASS +workshop_download_item 221100 $mod_id +quit
  # Re-create symlink (in case mod directory name changed)
done
```

---

## 7. Persistence & Storage

### What Needs Persistent Volumes

| Path | Contents | Volume |
|------|----------|--------|
| `/home/steam/dayz` | Server binaries | `dayz-server` |
| `/home/steam/profile` | Player data, logs, stats | `dayz-profile` |
| `/home/steam/mods` | Workshop mod files | `dayz-mods` |
| `/home/steam/serverDZ.cfg` | Server config | bind mount |
| `/home/steam/battleye` | BattlEye data | `dayz-battleye` |

### Player Data Location
Player hive (character persistence) lives in the profiles directory:
```
profile/storage_1/
  players/             ← player character data (GUID-based files)
  vars.dat             ← server-side variables
```

### Mission Storage
Map objects, loot, vehicles: also in profiles directory.

### Backup Strategy
```bash
# Backup profile directory (player data + server state)
tar czf backup-$(date +%Y%m%d-%H%M%S).tar.gz ~/profile/

# For Docker volumes
docker run --rm -v dayz-profile:/data -v $(pwd):/backup \
  alpine tar czf /backup/dayz-profile-$(date +%Y%m%d).tar.gz -C /data .
```

### Wipe Procedure
A "server wipe" deletes player data and/or loot/object spawns:
```bash
# Full wipe (players + world state)
rm -rf ~/profile/storage_1/

# Players only (keep world objects)
rm -rf ~/profile/storage_1/players/

# The server regenerates fresh state on next start
```

---

## 8. Community Docker Patterns

### Reference: razorbladex401/dayz-dedicated-server-k8s
- Base: `steamcmd/steamcmd:latest`
- AppID: `223350` with anonymous login
- Runs update on each container start (via entry.sh)
- Symlinks BattlEye files from server install to separate BEpath

### Key Community Gotchas

1. **Steam Guard blocks automation**: Use a dedicated Steam account with Steam Guard disabled (or app-specific password) for mod downloads
2. **Port consecutive rule**: Ports 2302–2305 must ALL be open; missing 2303–2305 causes "can't find server" in browser
3. **BattlEye symlinks**: Must exist before server start; if missing, server starts but kicks all players
4. **serverDZ.cfg location**: The `-config=` path is relative to the server binary's working directory
5. **CPU count tuning**: Setting `-cpuCount` higher than physical cores can degrade performance; start with `nproc - 1`
6. **File descriptor limits**: Production servers need `ulimit -n 65536` or equivalent in Docker's `--ulimit`
7. **Workshop downloads cache**: SteamCMD caches in `~/.steam`; mounting this as a volume speeds up mod updates
8. **Crash loop protection**: Server may silently exit on config errors; always check profile logs

---

## 9. Agent-Managed Infrastructure Patterns

### High-Value Automation Targets

| Task | Trigger | Notes |
|------|---------|-------|
| Auto-restart on crash | Process exit code | Handled by `restart: unless-stopped` in compose |
| Mod update check | Cron (daily) | Compare workshop file dates vs local |
| Scheduled wipe | Cron (weekly/monthly) | Announce in-game, stop server, wipe, restart |
| Player count monitoring | Polling | Query via A2S protocol on port+1 |
| Backup | Cron (hourly) | Tar gz profile volume to S3/NFS |
| Version update notification | Cron | Poll Steam API for app_update changes |
| BattlEye ban sync | Event-driven | Monitor BE ban log, sync to shared ban list |

### A2S Query (Player Count)
The Steam A2S protocol allows querying server status without joining:
```bash
# Using the a2s-python library or similar tool
# Query server info: sends to port 2303 (query port = game port + 1)
python3 -c "
import a2s
addr = ('your-server-ip', 2303)
info = a2s.info(addr)
print(f'Players: {info.player_count}/{info.max_players}')
"
```

### RCON Integration
DayZ supports BattlEye RCON on the configured port:
```bash
# Using bercon or similar RCON client
bercon -a <server-ip> -p 2310 -P <rcon-password> "say -1 Server restart in 5 minutes"
bercon -a <server-ip> -p 2310 -P <rcon-password> "#shutdown"
```

---

## Sources

- razorbladex401/dayz-dedicated-server-k8s (GitHub) — Dockerfile and entry.sh patterns
- community.bistudio.com/wiki/DayZ:Hosting_a_Linux_Server — Official BI Studio documentation
- Steam AppID 223350 — DayZ Server (anonymous login confirmed)
- Steam AppID 221100 — DayZ game (Workshop source for mods)
