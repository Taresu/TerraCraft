<p align="center">
  <img src="assets/terracraft-logo.png" alt="TerraCraft" width="420">
</p>

# TerraCraft (Terraria 3D)

Personal toolkit for hosting a **TerraCraft (3D Terraria)** dedicated server on Windows (optimized, scriptable, and Git-versioned) and keeping **tModLoader** achievement support in [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) automatically synced with upstream `main`.

> **Joining as a friend (PT-BR)?** Open [servidor-terraria-3d/COMO-ENTRAR.md](servidor-terraria-3d/COMO-ENTRAR.md) on GitHub — or, when downloaded on Windows, open `servidor-terraria-3d/COMO-ENTRAR.html` in your browser for one-click **Abrir na Steam** (`steam://`) buttons.

## Structure

- `servidor-terraria-3d/` — Windows server launcher and configuration (`iniciar-3d.bat`, `servidor3d.ps1`, `configuracao.txt`, `LEIA-ME.txt`, plus PT-BR friend guides `COMO-ENTRAR.md` for GitHub web and `COMO-ENTRAR.html` for offline Windows browsers).
- `tmodloader.patch` — patch adding tModLoader achievement tracking to `Guide2Achieve`.
- `.guide2achieve-base` — full commit SHA of `Taresu/Guide2Achieve` `main` currently synced with `tmodloader.patch`.
- `atualizar-guide2achieve.ps1` / `atualizar-guide2achieve.sh` — clone (first run) and rebase the local `Guide2Achieve/` checkout (gitignored) onto upstream `main`.
- `tests/test-servidor3d.ps1` — automated Windows PowerShell 5.1 & PowerShell 7+ test suite for the launcher.
- `scripts/check_workshop_updates.py` and `.3d-terraria-state.json` — stdlib-only checker that monitors Steam Workshop updates and fetches changelog notes for **3D Terraria** (`3856027527`) and **Steam Achievement Fix** (`3021379176`).
- `.github/workflows/watch-3d-terraria.yml` — runs 3 times a day (`0 */8 * * *`), updates `.3d-terraria-state.json`, and opens a GitHub Issue with the latest changelog, host checklist, and ready-to-paste PT-BR notice for friends.
- `.github/workflows/sync-guide2achieve.yml` — automatic upstream sync (every 6h), Linux + Windows tests, and portable Windows build (`Guide2Achieve-tModLoader-Windows-portable`).
- `.github/workflows/test-servidor.yml` — automated CI testing the server launcher on Windows PowerShell 5.1, PowerShell 7, and Linux checks.

## Hosting on Windows

1. Run `servidor-terraria-3d/iniciar-3d.bat`.
   - **No Hamachi, Tailscale, VPN, or router port forwarding:** in **Steam** mode (default, `-steam -lobby friends`), just keep Windows running, Steam open, and the server window open — friends join directly through your Steam friends list. You do **not** need the game client open for them to play (to join from the same PC, connect via **Multiplayer → Join via IP → `127.0.0.1`**, port `7777`).
   - **One-Enter startup:** remembers your last world and connection mode in `preferencias.json` (gitignored); 3D worlds are always listed first.
   - **Pre-flight checks:** verifies active mods (`TerraVoxel` and optional `SteamAchievementFix`), checks **Steam Workshop updates** for **3D Terraria** (`3856027527`) and **Steam Achievement Fix** (`3021379176`, when installed/enabled) with the changelog link (`-SemChecarMods` skips), checks TCP port availability, and checks that Steam is running in Steam mode.
   - **Fast backups:** compresses `.wld`, `.twld`, and `.terravoxel` together with `-CompressionLevel Fastest` into `backups/` (retains 20 copies per world; skip with `-SemBackup`).
   - **Ready-to-paste invite:** automatically generates a local random password in `senha.txt` (gitignored) and copies the invite message to the clipboard.
2. Share the PT-BR guide with friends: `servidor-terraria-3d/COMO-ENTRAR.md` (web link) or `servidor-terraria-3d/COMO-ENTRAR.html` (offline browser with `steam://` buttons).
3. Tuning server settings:
   - Tracked defaults: edit `servidor-terraria-3d/configuracao.txt` (keep `password=` empty). `upnp` is automatic (`0` in Steam mode, `1` in IP mode) and `npcstream=0` keeps enemy/boss sync smooth for small friend groups.
   - Per-PC overrides (without dirtying Git): create `servidor-terraria-3d/configuracao.local.txt` with only the `key=value` lines you want to override.
   - 3D Terraria **Gameplay settings** (`Enemy Spawn Rate`, `No Respawning During Boss Fights`, `Early Hardmode Calamity Rework`, `Hoiks`, `2D Terraria Movement Speeds`) follow the host's `Documents\My Games\Terraria\tModLoader\ModConfigs\`, shared with the dedicated server when hosted on the same Windows PC.

## Keeping Guide2Achieve synced with upstream `main`

`Guide2Achieve/` is gitignored and managed as its own clone of `https://github.com/Taresu/Guide2Achieve.git` with a local `tmodloader` branch:

- **Windows (PowerShell):**
  ```powershell
  .\atualizar-guide2achieve.ps1
  ```
- **Linux:**
  ```bash
  ./atualizar-guide2achieve.sh
  ```

On first run, the script clones `Taresu/Guide2Achieve` (`main`), creates the `tmodloader` branch, and applies `tmodloader.patch` with 3-way merge (`git am -3`). On subsequent runs, it fetches `origin/main` + tags, rebases `tmodloader`, validates `uv.lock`, runs tests, and regenerates `tmodloader.patch` and `.guide2achieve-base`.

### Automatic sync (GitHub Actions)

[`.github/workflows/sync-guide2achieve.yml`](.github/workflows/sync-guide2achieve.yml) runs every **6 hours** (and on manual dispatch in **Actions → Sync Guide2Achieve**):

1. Compares `Taresu/Guide2Achieve` `main` against `.guide2achieve-base`.
2. When upstream changes, reapplies `tmodloader.patch` (3-way merge + preserves the `## Unreleased` `CHANGELOG.md` bullet), refreshes `uv.lock`, runs the full Linux (`xvfb`) test suite, and commits the updated patch and `.guide2achieve-base` back to `main`.
3. Runs Windows offscreen tests, builds **`Guide2Achieve-tModLoader-Windows-portable`** (PyInstaller + smoke test), and uploads the artifact for **30 days**.
4. Opens a GitHub **Issue** automatically if a real merge conflict or test failure happens.

> **Sharing Guide2Achieve with friends:** the official installer and auto-updater point to `Taresu/Guide2Achieve`. To test tModLoader support with friends on Windows, download `Guide2Achieve-tModLoader-Windows-portable` from **Actions → Sync Guide2Achieve**, extract the ZIP, and run `Guide2Achieve.exe`.

## Achievements & known limitations

- **Guide2Achieve + tModLoader:** reads tModLoader's `achievements.dat` directly and shows trophies, the in-game panel, and Platinum **without needing Steam Achievement Fix**. Known limits: Platinum counts **~115 tModLoader achievements** (vs. 137 on Steam), stays outside the Trophy Room, ignores mod-added achievements, records unlock dates only while the app is open, and still needs real-world testing on Windows with 3D Terraria.
- **Steam Achievement Fix (optional, Workshop ID `3021379176`):** attempts to sync tModLoader achievements to vanilla Terraria on Steam when the game closes (current chat command is `/saf push`, not `/pushallachievements`). Must be enabled by both server and clients; community reports are mixed.
- **3D Terraria (`TerraVoxel`, Workshop ID `3856027527`):** multiplayer is marked *experimental*. The author recommends playing *standalone* — officially supported utility mods are **Magic Storage**, **Quality of Terraria**, **Pixelated Backgrounds**, **Munchies Consumables Checklist**, **Begone, Evil!**, and **Friendly NPCs Don't Die**.
  - **Always review updates:** [3D Terraria Steam Workshop changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527) (everyone in multiplayer must run the exact same version). [`.github/workflows/watch-3d-terraria.yml`](.github/workflows/watch-3d-terraria.yml) checks 3 times a day and opens an Issue with the release notes, host checklist, and a ready-to-paste PT-BR friend notice whenever a new update drops.
  - **Platforms:** PC only (mobile and consoles cannot join; on Switch, the workaround is streaming via Moonlight).

## Security

- No passwords, IPs, world backups, or personal paths are committed (`password=` emptiness is enforced in CI; `senha.txt`, `configuracao.local.txt`, `preferencias.json`, `serverconfig-3d.txt`, and `backups/` are gitignored).
- In Steam mode (default), the server runs with `-lobby friends` (Steam friends only), a locally generated 8-character CSPRNG password, `upnp=0` (no router ports opened), and `secure=1`.
- Actions workflows use minimal permissions (`test-servidor.yml` is `contents: read`; `sync-guide2achieve.yml` does not run on `pull_request`).
