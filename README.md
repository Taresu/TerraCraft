<p align="center">
  <img src="assets/terracraft-logo.png" alt="TerraCraft" width="420">
</p>

# TerraCraft (Terraria 3D)

Everything you need to play and host **3D Terraria (TerraVoxel)** with friends on Windows — plus **tModLoader achievement tracking** in [Guide2Achieve](https://github.com/Taresu/Guide2Achieve).

> **Joining as a friend (PT-BR)?** Read [servidor-terraria-3d/COMO-ENTRAR.md](servidor-terraria-3d/COMO-ENTRAR.md) on GitHub, or open `guia/COMO-ENTRAR.html` from the Client ZIP below for one-click **Abrir na Steam** (`steam://`) buttons.

---

## 1. Choose your download (Windows, no GitHub login needed)

| Who are you? | Download | What's inside |
| :--- | :--- | :--- |
| **Joining a server (Client)** | [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) | Portable `Guide2Achieve.exe` (with tModLoader support) + offline PT-BR guide (`guia/COMO-ENTRAR.html`). |
| **Hosting a server (Server)** | [**`TerraCraft-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Server-Windows.zip) | `servidor-terraria-3d/iniciar-3d.bat`, launcher script, default config, and guides. |

All builds are published on the [`terracraft-latest` Release page](https://github.com/Taresu/TerraCraft/releases/tag/terracraft-latest). If you host **and** play on the same PC, download both ZIPs.

---

## 2. Step-by-step: Joining a server (Players)

> **PC only:** tModLoader does not run on mobile or consoles (on Switch, the workaround is streaming via Moonlight). No Hamachi, Tailscale, VPN, or router port forwarding is required in Steam mode.

1. **Install tModLoader and the mods (one time)**
   - [tModLoader on Steam](https://store.steampowered.com/app/1281930/tModLoader/) (free if you own Terraria).
   - [3D Terraria (`TerraVoxel`, ID `3856027527`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527).
   - [Steam Achievement Fix (ID `3021379176`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176) — required on both sides if enabled on the server (syncs achievements to Steam via `/saf push` or on game close).
2. **Start Guide2Achieve *(optional, recommended)***
   - Download and extract [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip).
   - Run `Guide2Achieve/Guide2Achieve.exe` before opening the game.
3. **Join the server**
   - **Via Steam (default, no password):** right-click the host in your Steam friends list → **Join Game** (or in tModLoader: **Multiplayer → Join via Steam**). Mods sync automatically.
   - **Via IP (only if the host sends IP/port/password):** open **Multiplayer → Join via IP** and enter the IP, port, and password separately.
4. **Configure 3D controls (first time only)**
   - Open **Settings → Controls** and click **Default** (or bind manually) for **`Free Cursor`**, **`Crouch`**, **`Third Person Camera`**, and **`3D Settings`**.

> **Version mismatch error?** Close tModLoader, let Steam update **3D Terraria** in **Downloads**, and reopen the game (everyone must run the exact same mod version).

---

## 3. Step-by-step: Hosting a server (Windows)

1. **Prepare the world (one time)**
   - Install **tModLoader**, enable **3D Terraria** (and optionally **Steam Achievement Fix**), and reload mods.
   - In-game, create a new world with size **`3D World`**, enter it once, then exit to the menu (a dedicated server cannot generate a 3D world on its own, and vanilla `1.4.6.2` worlds do not open in tModLoader).
2. **Extract and launch**
   - Download and extract [**`TerraCraft-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Server-Windows.zip) (or clone this repository).
   - Run **`servidor-terraria-3d/iniciar-3d.bat`**.
3. **Press `Enter` to start**
   - Remembers your last world and connection mode in `preferencias.json` (gitignored); 3D worlds are always listed first.
   - **Steam mode (default, `-steam -lobby friends`):** passwordless, `upnp=0`, no VPN or router port forwarding needed — just keep Windows, Steam, and the server window open.
   - **IP mode (`-nosteam`):** auto-generates a 10-character password in `senha.txt` (gitignored), sets `upnp=1`, and copies the ready-to-paste invite to the clipboard.
   - **Automatic pre-flight checks:** active mods (`TerraVoxel`, optional `SteamAchievementFix`), unbound 3D controls in `input profiles.json`, Steam Workshop updates (`-SemChecarMods` skips), TCP port availability, and Steam running in Steam mode.
4. **Play from the same PC**
   - In tModLoader, go to **Multiplayer → Join via IP** → **`127.0.0.1`** (next screen: port **`7777`**). You do not need the game client open for friends to play.
   - Also run `Guide2Achieve/Guide2Achieve.exe` from the Client ZIP if you want live trophies on the host PC.
5. **Shut down safely**
   - Always type **`exit`** in the server window so the world saves cleanly. Closing with `X` can lose progress.

### Worlds, backups & tuning

- **Shared saves:** the server reads and saves directly in `Documents\My Games\Terraria\tModLoader\Worlds\` (`.wld`, `.twld`, and `.terravoxel`) and shares `ModConfigs\` (3D Terraria Gameplay settings) with the host's game. **Never open the same world in Singleplayer/Host & Play and the dedicated server at the same time.**
- **Automatic backups:** every launch via `iniciar-3d.bat` zips `.wld` + `.twld` + `.terravoxel` together into `servidor-terraria-3d/backups/` (keeps 20 copies per world; skip with `-SemBackup`). All three must always be kept and restored together.
- **Custom settings:** tracked defaults live in `servidor-terraria-3d/configuracao.txt` (keep `password=` empty; `npcstream=0` keeps enemy/boss sync smooth for small groups). Put per-PC overrides in `servidor-terraria-3d/configuracao.local.txt` (gitignored).

---

## 4. Good to know (3D Terraria & Achievements)

- **3D Terraria (`TerraVoxel`, ID `3856027527`):** multiplayer is marked *experimental*. The author recommends playing *standalone* — officially supported utility mods are **Magic Storage**, **Quality of Terraria**, **Pixelated Backgrounds**, **Munchies Consumables Checklist**, **Begone, Evil!**, and **Friendly NPCs Don't Die**.
  - *Shared (server-synced):* terrain, placed blocks/objects, doors, placed wires, player positions, creatures (movement, hits, damage, deaths, projectiles), item drops (one drop in the world — first to reach it gets it), chests (one player at a time), town NPCs, Lunar event progress, and **Magic Storage**.
  - *Experimental:* shared summons and invasions.
  - *Local-only (not synced across players):* liquid simulation, wire signals, and other mods' machines.
  - Always check the [3D Terraria Steam Workshop changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527) when updating.
- **Guide2Achieve + tModLoader:** reads tModLoader's `achievements.dat` directly and shows trophies, the in-game panel, and Platinum **without needing Steam Achievement Fix**. It keeps tModLoader separate ("from scratch" 3D progress) and automatically pulls the real Steam unlock date from Terraria's Steam stats when an achievement is unlocked in both (e.g. via Steam Achievement Fix), without duplicate pop-ups.
  - *Known limits:* Platinum counts **~115 tModLoader achievements** (vs. 137 on Steam), stays outside the Trophy Room, ignores mod-added achievements, and still needs real-world Windows testing with 3D Terraria.
- **Steam Achievement Fix (`3021379176`):** attempts to sync tModLoader achievements to vanilla Terraria on Steam (`/saf push` in chat or on close) so they also show up on Steam and in Guide2Achieve's Trophy Room. Must be enabled on both server and clients; community reports are mixed.

---

## 5. For maintainers (Repository, Automation & Security)

- **Structure:**
  - `servidor-terraria-3d/` — Windows server launcher, config, and PT-BR guides (`COMO-ENTRAR.md`, `COMO-ENTRAR.html`, `LEIA-ME.txt`).
  - `tmodloader.patch` & `.guide2achieve-base` — patch adding tModLoader achievement tracking on top of `Taresu/Guide2Achieve` `main`.
  - `atualizar-guide2achieve.ps1` / `atualizar-guide2achieve.sh` — clone and rebase the local gitignored `Guide2Achieve/` checkout onto upstream `main`.
  - `tests/test-servidor3d.ps1` — launcher test suite (Windows PowerShell 5.1 & PowerShell 7+).
  - `scripts/check_workshop_updates.py` & `.3d-terraria-state.json` — stdlib-only Workshop update & changelog checker for `3856027527` and `3021379176`.
- **GitHub Actions workflows:**
  - [`.github/workflows/sync-guide2achieve.yml`](.github/workflows/sync-guide2achieve.yml) — syncs with upstream `Guide2Achieve` `main` (every 6h, manual dispatch, or pushes to `tmodloader.patch` / `servidor-terraria-3d/**` / `assets/terracraft-logo.png`), runs Linux + Windows tests, builds and attests both `TerraCraft-Client-Windows.zip` and `TerraCraft-Server-Windows.zip`, and publishes them to the rolling [`terracraft-latest`](https://github.com/Taresu/TerraCraft/releases/tag/terracraft-latest) Release.
  - [`.github/workflows/watch-3d-terraria.yml`](.github/workflows/watch-3d-terraria.yml) — checks Workshop updates 3×/day and opens a GitHub Issue with release notes, host checklist, and a PT-BR notice for friends.
  - [`.github/workflows/test-servidor.yml`](.github/workflows/test-servidor.yml) — runs launcher tests on Windows PS 5.1 / PS 7 plus Linux lint/SHA-pinning/empty-password checks.
- **Security:**
  - Steam mode defaults to `-lobby friends` (or `-Lobby private` for invite-only), passwordless with `upnp=0`; IP mode generates a local **10-character CSPRNG password** (`senha.txt`); `secure=1` (warns if disabled); port range validation (`1..65535`); newline stripping in `serverconfig-3d.txt`.
  - `password=` emptiness in `configuracao.txt` is enforced in CI; `senha.txt`, `configuracao.local.txt`, `preferencias.json`, `serverconfig-3d.txt`, and `backups/` are gitignored.
  - Every GitHub Action is pinned to a 40-char commit SHA (enforced in CI), workflows use least-privilege permissions and `persist-credentials: false` on read-only jobs, `uv` and `pyinstaller` are version-pinned with `--locked` installs, and Release ZIPs carry build provenance attestations (`gh attestation verify`).
  - `scripts/check_workshop_updates.py` restricts requests/redirects to `https://` on `api.steampowered.com` and `steamcommunity.com`, caps response size, allowlists mod titles, sanitizes control/ANSI/bidi/code-fence sequences, and wraps Workshop notes in untrusted-data markers inside Issues.
