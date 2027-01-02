# Joining a TerraCraft Server (Players)

> **Looking for the Portuguese (PT-BR) friend guide?** Open [servidor-terraria-3d/COMO-ENTRAR.md](../servidor-terraria-3d/COMO-ENTRAR.md) on GitHub, or open `guia/COMO-ENTRAR.html` from the Client ZIP in a Windows browser for one-click **Abrir na Steam** (`steam://`) buttons.

> **PC only:** tModLoader does not run on mobile or consoles (on Switch, the workaround is streaming via Moonlight). In Steam mode, no Hamachi, Tailscale, VPN, or router port forwarding is required.

## 1. Download and extract the Client package

Download [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) (no GitHub login needed) and extract the whole folder.

## 2. Run `Jogar-TerraCraft.bat`

Double-click **`Jogar-TerraCraft.bat`**. Before opening the game, it automatically:

1. Checks if **Steam** is running.
2. Checks if **tModLoader** is installed (offers to open it in Steam if missing).
3. Checks if **3D Terraria** (`3856027527`) and **Steam Achievement Fix** (`3021379176`) are installed and up to date on Steam Workshop (offers one-click links to subscribe or open Steam Downloads).
4. Checks if **`Guide2Achieve/Guide2Achieve.exe`** is present and starts it automatically so live trophies, the in-game panel, and Platinum work.
5. Checks `input profiles.json` and warns if any essential **3D Terraria** controls are still unbound.
6. Launches **tModLoader** via Steam (`steam://rungameid/1281930`).

> **Windows SmartScreen:** on first run, Windows may show a warning for unsigned `.bat` or `.exe` files downloaded from GitHub. Click **More info → Run anyway**.

### Manual Steam links (for reference)

- [tModLoader on Steam](https://store.steampowered.com/app/1281930/tModLoader/) (free if you own Terraria)
- [3D Terraria (`TerraVoxel`, Workshop ID `3856027527`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527)
- [Steam Achievement Fix (Workshop ID `3021379176`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176) — required on both server and client if enabled on the server (syncs achievements to Steam via `/saf push` or on game close)

## 3. Connect to the server

- **Via Steam (default, no password):** open your Steam friends list, right-click the host → **Join Game** (or in tModLoader: **Multiplayer → Join via Steam**). Enabled mods sync automatically.
- **Via IP (only if the host sends IP/port/password):** in tModLoader, open **Multiplayer → Join via IP** and enter the IP, port, and password on each prompt screen separately.

## 4. Configure 3D controls (first time only)

The first time you enter a 3D world, four controls start unbound: **`Free Cursor`**, **`Crouch`**, **`Third Person Camera`**, and **`3D Settings`**.

Open **Settings → Controls** and click **Default** (or bind them manually). `Jogar-TerraCraft.bat` flags whichever ones are still missing every time you launch.

## Version mismatch error

3D Terraria updates frequently and requires the **exact same version** for everyone in multiplayer:

1. Close tModLoader.
2. Let Steam update the mod in **Downloads** (`steam://open/downloads`).
3. Reopen the game via `Jogar-TerraCraft.bat` (the host also needs to restart the server if updated on their side).
