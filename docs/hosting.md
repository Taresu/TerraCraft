# Hosting a Xablaria Server (Windows)

The dedicated server keeps the world running independently from your game client — so friends can play without your client open, and a client crash won't drop everyone from the world.

## 1. One-time world setup

1. Install **tModLoader** from Steam and enable [**3D Terraria** (`3856027527`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527) by [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431).
   - Optionally enable [**Steam Achievement Fix** (`3021379176`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176) by [K0bus](https://steamcommunity.com/id/ik0bus) and [creosote bush](https://steamcommunity.com/id/oli_h) if you want achievements synced to Steam. Because it runs on both sides, enabling it on the server automatically requires it for every connecting player.
2. Reload mods in tModLoader.
3. In-game, create a new world with size **`3D World`**, enter it once, then exit to the menu.
   - A dedicated server cannot generate a 3D world on its own.
   - Vanilla Terraria `1.4.6.2` worlds do not open in tModLoader.

## 2. Extract and run `start-server.bat`

1. Download and extract [**`Xablaria-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Server-Windows.zip) (or `git clone` this repository).
2. Run **`server/start-server.bat`**.
3. On the first run, pick your world (3D worlds are listed first) and connection mode; subsequent runs remember them in `preferences.json` (gitignored) for a **one-Enter** startup.

### Local Server Dashboard

When the server starts, `server/dashboard.ps1` starts a local web control panel bound strictly to **`http://127.0.0.1:<port>/`** (first free port from `7778..7797`, no admin/firewall changes needed) protected by a random 32-char session token. It does not auto-open a browser tab by default; once the server finishes loading, it prints a Ctrl+clickable link right in the terminal (pass `-AbrirNavegador` to open it automatically when ready):

- **Live console log:** color-coded streaming log (joins/leaves, chat, warnings, errors, server ready), text/level filters, auto-scroll toggle, copy view, and persistent log files in `server/logs/` (retains 20 newest).
- **Live status cards:** server state (`Iniciando` / `Online` / `Desligando` / `Desligado`), online players count and list, uptime, error count, local address (`127.0.0.1:7777` + copy button), and recent backups.
- **Quick controls & command bar** (the dashboard is in PT-BR): `Salvar mundo` (save), `Amanhecer` (dawn), `Meio-dia` (noon), `Anoitecer` (dusk), `Meia-noite` (midnight), `Atualizar jogadores` (refresh players), `Criar backup` (saves, waits for the world files to stop changing for 3 seconds, then zips `.wld` + `.twld` + `.terravoxel`), `Parar e salvar` (clean `exit`), and a command box with Up/Down history.
- **Security:** loopback-only (`127.0.0.1`), constant-time token check on every `/api/*` request, strict Content Security Policy, and safe `textContent` rendering to prevent XSS from player names or chat.

### Connection modes

- **Steam mode (default, `-steam -lobby friends`):** passwordless, sets `upnp=0`, and requires **no** Hamachi, Tailscale, VPN, or router port forwarding. Keep Windows running, Steam open, and the server window open.
  - Pass `-Lobby private` for an invite-only Steam lobby.
- **IP mode (`-nosteam`):** automatically generates a 10-character CSPRNG password in `password.txt` (gitignored), sets `upnp=1`, and copies a ready-to-paste invite with IP, port, and password to the clipboard. The detected IP is usually a local one that works only on the same network; the launcher warns when that is the case.

### Automatic pre-flight checks

On every launch, `server.ps1`:

- Checks active mods (`TerraVoxel` and optional `SteamAchievementFix`).
- Checks `input profiles.json` and warns if any of the 4 essential 3D controls (`Free Cursor`, `Crouch`, `Third Person Camera`, `3D Settings`) are still unbound.
- Checks Steam Workshop updates for `3856027527` and `3021379176` (when installed/enabled) and prints the changelog link for `3856027527` if outdated.
- Checks TCP port availability (`7777` by default) and that Steam is running (in Steam mode).

### Optional CLI flags

- `-Direto` — skips the interactive summary and launches immediately with saved defaults.
- `-SemBackup` — skips the startup world backup ZIP.
- `-SemChecarMods` — skips the Steam Workshop update check.
- `-Lobby private` — uses a private Steam lobby instead of `friends`.
- `-NoDashboard` — disables the local web dashboard and runs directly in the console. In this mode `Ctrl+C` and the window `X` are **not** intercepted and may close without saving: type `exit`.
- `-AbrirNavegador` — automatically opens the dashboard in the browser once the server is ready.
- `-NoBrowser` — legacy flag kept for compatibility (browser auto-open is now off by default).

## 3. Playing from the same PC

1. Open tModLoader (or run **`play-xablaria.bat`** from [**`Xablaria-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Client-Windows.zip) if you also want live Guide2Achieve trophies).
2. Go to **Multiplayer → Join via IP**.
3. Enter **`127.0.0.1`** on the first screen (do **not** append `:7777` there), then **`7777`** on the port screen.
4. **Connection blocked locally?** Third-party firewalls (e.g., Avast) sometimes block local loopback connections for tModLoader's bundled `dotnet.exe` (`steamapps\common\tModLoader\dotnet\dotnet.exe`). Allow `dotnet.exe` in your firewall application rules and verify the server console has printed `Server started`.

## 4. Shutting down safely

Always click **Parar e salvar** on the dashboard, type **`exit`**, or press **`Ctrl+C`** in the server window (`Ctrl+C` is safely intercepted to send `exit` and wait for the save to finish, except with `-NoDashboard`). Closing with the window **`X`** button makes a best-effort `exit` save via Windows' close handler, but Windows enforces a ~5-second timeout before terminating the console, so large 3D worlds should still use **Parar e salvar**, **`exit`**, or **`Ctrl+C`**.

## 5. Coming from a TerraCraft package

Xablaria is the same project under a new name. Worlds and characters live in the Terraria folder and do not change. The ZIP has a new name, so Windows extracts it to a new folder. With the server off, copy whichever of these exist from the old `server` folder to the new one: `backups/`, `config.local.txt`, `password.txt`, and `preferences.json`. Keep the old folder until you have checked the backups.

Players have nothing to copy. An old `play-terracraft.bat` keeps working in its own folder.

## 6. Worlds, backups, and tuning

- **Shared saves and mod configs:** the dedicated server reads and writes directly to `Documents\My Games\Terraria\tModLoader\Worlds\` (`.wld`, `.twld`, and `.terravoxel`) and shares `ModConfigs\` (3D Terraria Gameplay settings: `Enemy Spawn Rate`, `No Respawning During Boss Fights`, `Early Hardmode Calamity Rework`, `Hoiks`, `2D Terraria Movement Speeds`).
  - **Never** open the same world in Singleplayer/Host & Play and the dedicated server at the same time.
- **Automatic backups:** every launch via `start-server.bat` (and the dashboard **Criar backup** button) compresses `.wld`, `.twld`, and `.terravoxel` together (`-CompressionLevel Fastest`) into `server/backups/` and keeps the **20 most recent copies per world**, matched by exact world name. Worlds with any single file of 2 GB or more exceed what `Compress-Archive` supports: copy the `Worlds` folder manually and start with `-SemBackup`.
  - All three entries are always required together — without `.terravoxel`, 3D builds are lost.
  - To restore, stop the server and extract the ZIP into `Documents\My Games\Terraria\tModLoader\Worlds\`.
- **Server configuration:**
  - Tracked defaults live in `server/config.txt` (keep `password=` empty; `upnp` is automatic and `npcstream=0` keeps enemy/boss sync smooth for small groups — use `30` or `60` on limited bandwidth).
  - Put per-PC overrides in `server/config.local.txt` (gitignored) with only the `key=value` lines you want to change.
  - To rotate the IP-mode password, delete `server/password.txt` or set `password=` in `server/config.local.txt`.

---

**See also:** [Joining a server (players)](joining.md) · [3D Terraria & achievements](3d-and-achievements.md) · [Maintainers guide](maintainers.md)
