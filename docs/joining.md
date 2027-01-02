# Joining a TerraCraft Server (Players)

> **Looking for the Portuguese (PT-BR) friend guide?** Open [server/JOIN-GUIDE-PTBR.md](../server/JOIN-GUIDE-PTBR.md) on GitHub, or open `guide/JOIN-GUIDE-PTBR.html` from the Client ZIP in a Windows browser for one-click **Abrir na Steam** (`steam://`) buttons.

> **PC only:** tModLoader does not run on mobile or consoles (on Switch, the workaround is streaming via Moonlight). In Steam mode, no Hamachi, Tailscale, VPN, or router port forwarding is required.

## 1. Download and extract the Client package

Download [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) (no GitHub login needed) and extract the whole folder.

## 2. Run `play-terracraft.bat`

Double-click **`play-terracraft.bat`**. Before opening the game, it automatically:

1. Checks if **Steam** is running.
2. Checks if **tModLoader** is installed (offers to open it in Steam if missing).
3. Checks if **3D Terraria** (`3856027527`, required) is installed and up to date on Steam Workshop (offers one-click links to subscribe or open Steam Downloads), and mentions **Steam Achievement Fix** (`3021379176`, optional) when it is missing.
4. Checks if **`Guide2Achieve/Guide2Achieve.exe`** is present and starts it automatically so live trophies, the in-game panel, and Platinum work. **No Steam Web API key is required** for live trophies, the tModLoader panel, icons, rarities, or Platinum (the key is optional and only for the Steam Trophy Room).
5. Checks `input profiles.json` and warns if any essential **3D Terraria** controls are still unbound.
6. Launches **tModLoader** via Steam (`steam://rungameid/1281930`).

> **Windows SmartScreen:** on first run, Windows may show a warning for unsigned `.bat` or `.exe` files downloaded from GitHub. Click **More info → Run anyway**.

### Manual Steam links (for reference)

- [tModLoader on Steam](https://store.steampowered.com/app/1281930/tModLoader/) (tModLoader Team — free if you own [Terraria](https://store.steampowered.com/app/105600/Terraria/) by Re-Logic)
- [3D Terraria (`TerraVoxel`, Workshop ID `3856027527`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527) by [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431)
- [Steam Achievement Fix (Workshop ID `3021379176`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176) by [K0bus](https://steamcommunity.com/id/ik0bus) and [creosote bush](https://steamcommunity.com/id/oli_h) — required on both server and client if enabled on the server (syncs achievements to Steam via `/saf push` or on game close)
- [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) by [Taresu](https://github.com/Taresu) (bundled inside `TerraCraft-Client-Windows.zip`)

## 3. Connect to the server

- **Via Steam (default, no password):** open your Steam friends list, right-click the host → **Join Game** (or in tModLoader: **Multiplayer → Join via Steam**). If the server uses mods you don't have, tModLoader lists them and asks you to confirm before it downloads them and reloads. If the host enabled `TerraCraft Achievement Announcer`, it shows up there as a mod from outside the Workshop; players don't need to compile it.
- **Via IP (only if the host sends IP/port/password):** in tModLoader, open **Multiplayer → Join via IP** and enter the IP, port, and password on each prompt screen separately.

## 4. Configure 3D controls (first time only)

The first time you enter a 3D world, four controls start unbound: **`Free Cursor`**, **`Crouch`**, **`Third Person Camera`**, and **`3D Settings`**.

Open **Settings → Controls** and click **Default** (or bind them manually). `play-terracraft.bat` flags whichever ones are still missing every time you launch.

## Version mismatch error

3D Terraria updates frequently and requires the **exact same version** for everyone in multiplayer:

1. Close tModLoader.
2. Let Steam update the mod in **Downloads** (`steam://open/downloads`).
3. Reopen the game via `play-terracraft.bat` (the host also needs to restart the server if updated on their side).

---

**See also:** [3D Terraria & achievements](3d-and-achievements.md) · [Hosting guide (Windows)](hosting.md)
