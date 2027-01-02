# Hosting a TerraCraft Server (Windows)

The dedicated server keeps the world running independently from your game client — so friends can play without your client open, and a client crash won't drop everyone from the world.

## 1. One-time world setup

1. Install **tModLoader** from Steam and enable **3D Terraria** (`3856027527`).
   - Optionally enable **Steam Achievement Fix** (`3021379176`) if you want achievements synced to Steam. Because it runs on both sides, enabling it on the server automatically requires it for every connecting player.
2. Reload mods in tModLoader.
3. In-game, create a new world with size **`3D World`**, enter it once, then exit to the menu.
   - A dedicated server cannot generate a 3D world on its own.
   - Vanilla Terraria `1.4.6.2` worlds do not open in tModLoader.

## 2. Extract and run `iniciar-3d.bat`

1. Download and extract [**`TerraCraft-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Server-Windows.zip) (or `git clone` this repository).
2. Run **`servidor-terraria-3d/iniciar-3d.bat`**.
3. On the first run, pick your world (3D worlds are listed first) and connection mode; subsequent runs remember them in `preferencias.json` (gitignored) for a **one-Enter** startup.

### Connection modes

- **Steam mode (default, `-steam -lobby friends`):** passwordless, sets `upnp=0`, and requires **no** Hamachi, Tailscale, VPN, or router port forwarding. Keep Windows running, Steam open, and the server window open.
  - Pass `-Lobby private` for an invite-only Steam lobby.
- **IP mode (`-nosteam`):** automatically generates a 10-character CSPRNG password in `senha.txt` (gitignored), sets `upnp=1`, and copies a ready-to-paste invite with IP, port, and password to the clipboard.

### Automatic pre-flight checks

On every launch, `servidor3d.ps1`:

- Checks active mods (`TerraVoxel` and optional `SteamAchievementFix`).
- Checks `input profiles.json` and warns if any of the 4 essential 3D controls (`Free Cursor`, `Crouch`, `Third Person Camera`, `3D Settings`) are still unbound.
- Checks Steam Workshop updates for `3856027527` and `3021379176` (when installed/enabled) and prints the changelog link for `3856027527` if outdated.
- Checks TCP port availability (`7777` by default) and that Steam is running (in Steam mode).

### Optional CLI flags

- `-Direto` — skips the interactive summary and launches immediately with saved defaults.
- `-SemBackup` — skips the startup world backup ZIP.
- `-SemChecarMods` — skips the Steam Workshop update check.
- `-Lobby private` — uses a private Steam lobby instead of `friends`.

## 3. Playing from the same PC

1. Open tModLoader (or run **`Jogar-TerraCraft.bat`** from [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) if you also want live Guide2Achieve trophies).
2. Go to **Multiplayer → Join via IP**.
3. Enter **`127.0.0.1`** on the first screen (do **not** append `:7777` there), then **`7777`** on the port screen.
4. **Connection blocked locally?** Third-party firewalls (e.g., Avast) sometimes block local loopback connections for tModLoader's bundled `dotnet.exe` (`steamapps\common\tModLoader\dotnet\dotnet.exe`). Allow `dotnet.exe` in your firewall application rules and verify the server console has printed `Server started`.

## 4. Shutting down safely

Always type **`exit`** in the server window so the world saves cleanly. Closing with the window `X` button can lose recent progress.

## 5. Worlds, backups, and tuning

- **Shared saves and mod configs:** the dedicated server reads and writes directly to `Documents\My Games\Terraria\tModLoader\Worlds\` (`.wld`, `.twld`, and `.terravoxel`) and shares `ModConfigs\` (3D Terraria Gameplay settings: `Enemy Spawn Rate`, `No Respawning During Boss Fights`, `Early Hardmode Calamity Rework`, `Hoiks`, `2D Terraria Movement Speeds`).
  - **Never** open the same world in Singleplayer/Host & Play and the dedicated server at the same time.
- **Automatic backups:** every launch via `iniciar-3d.bat` compresses `.wld`, `.twld`, and `.terravoxel` together (`-CompressionLevel Fastest`) into `servidor-terraria-3d/backups/` and keeps the **20 most recent copies per world**.
  - All three entries are always required together — without `.terravoxel`, 3D builds are lost.
  - To restore, stop the server and extract the ZIP into `Documents\My Games\Terraria\tModLoader\Worlds\`.
- **Server configuration:**
  - Tracked defaults live in `servidor-terraria-3d/configuracao.txt` (keep `password=` empty; `upnp` is automatic and `npcstream=0` keeps enemy/boss sync smooth for small groups — use `30` or `60` on limited bandwidth).
  - Put per-PC overrides in `servidor-terraria-3d/configuracao.local.txt` (gitignored) with only the `key=value` lines you want to change.
  - To rotate the IP-mode password, delete `servidor-terraria-3d/senha.txt` or set `password=` in `configuracao.local.txt`.
