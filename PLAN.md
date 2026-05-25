# PLAN: DayZ Dedicated Server — Docker + Agent Infrastructure

## Task Restatement

Build a production-ready Docker recipe for running a DayZ dedicated server on Linux, analogous to gonzih/docker-cs2-server but purpose-built for DayZ. Includes: Dockerfile, docker-compose, server config example, operational scripts, and comprehensive documentation.

## Research Findings Summary

### AppIDs & Login
- **DayZ Dedicated Server tool**: AppID `223350` — anonymous SteamCMD login works
- **DayZ game (for Workshop mods)**: AppID `221100` — requires authenticated login for workshop downloads
- Linux dedicated server is in the stable branch (main game client as of 2024)

### Server Binary & Launch Flags
Binary: `DayZServer` (located in install dir)
```
DayZServer \
  -config=serverDZ.cfg \
  -port=2302 \
  -cpuCount=4 \
  -profiles=./profile \
  -BEpath=./battleye \
  -mod=@mod1;@mod2 \
  -adminlog -netlog --dologs --freezeCheck
```

### Ports
| Port | Protocol | Purpose |
|------|----------|---------|
| 2302 | UDP | Game port (primary, configurable) |
| 2303 | UDP | Steam query (game port + 1, auto) |
| 2304 | UDP | (game port + 2, auto) |
| 2305 | UDP | BattlEye (game port + 3, auto) |
| 8766 | UDP | Steam VAC/master |
| 27016 | UDP | Steam GameServer |
| 2310 | TCP | RCON (optional) |

### Directory Layout
```
/home/steam/
  dayz/           ← server install (steamcmd +force_install_dir)
  profile/        ← logs, player data, server profile
  battleye/       ← BattlEye binaries (symlinked from dayz/battleye/)
  mods/           ← workshop mod directories (@modname/)
  serverDZ.cfg    ← server configuration
```

### Mods Workflow
1. Download via SteamCMD: `+workshop_download_item 221100 <mod_id>`
2. Workshop files land in `~/.steam/SteamApps/workshop/content/221100/<mod_id>/`
3. Symlink each mod into server dir as `@modname`
4. Pass to server: `-mod=@mod1;@mod2;@mod3`

### BattlEye
- `beserver_x64.dll` and `beserver_x64.so` must be in BEpath
- Typically symlinked from `dayz/battleye/` to a separate `battleye/` dir

### serverDZ.cfg Key Fields
- `hostname`, `password`, `passwordAdmin`
- `maxPlayers`, `verifySignatures`, `forceSameBuild`
- `disableVoN`, `vonCodecQuality`
- `lightingConfig`, `timeAcceleration`
- Mission file path

## Approaches

### Approach A: Single-stage steamcmd base image (CHOSEN)
Use `steamcmd/steamcmd:latest` as base. Install deps, create steam user, run update on first boot via entrypoint script. Simple, matches community patterns, proven by razorbladex401 k8s repo.

**Pro**: Simple, matches what works, minimal image size concerns
**Con**: First start requires downloading ~2GB of server files

### Approach B: Multi-stage build with pre-baked server
Bake server files into image at build time (requires authenticated Steam in build).

**Pro**: Fast container start
**Con**: Image is huge (~5GB+), Steam auth in CI is messy, stale binaries

### Approach C: Init container / sidecar pattern
Separate container just for SteamCMD downloads writing to shared volume.

**Pro**: Clean separation
**Con**: Overly complex for most use cases; k8s-specific

## Decision: Approach A

Single-stage, entrypoint-managed install/update. Keeps things simple and operational.

## Files to Touch

- `PLAN.md` (this file)
- `TODO.md`
- `RESEARCH.md`
- `Dockerfile`
- `docker-compose.yml`
- `serverDZ.cfg.example`
- `README.md`
- `scripts/start.sh`
- `scripts/update.sh`
- `scripts/wipe.sh`

## Risks & Unknowns

1. SteamCMD anonymous vs auth: AppID 223350 server tool is anonymous; workshop mods need auth
2. BattlEye Linux support: dll + so both needed, symlink pattern is known
3. Linux dedicated server: Available in stable since ~2023, AppID 223350 confirmed
4. Mod symlink paths vary by SteamCMD install location
5. Server may need `ulimit` adjustments for production (file descriptors)
