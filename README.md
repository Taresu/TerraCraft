<p align="center">
  <img src="assets/xablaria-logo.png" alt="Xablaria logo: five friends cheering on a floating island of blocks, with fires and a forest at night" width="380">
</p>

# Xablaria - Xablau Experience

**Terraria in 3D with your friends.** 0% strategy, 100% chaos!

Everything to play and host **3D Terraria (`TerraVoxel`)** on Windows, with automatic **tModLoader** achievement tracking via [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) and a local live **Server Dashboard**.

> **Formerly TerraCraft.** The new name comes from *xablau*, what our group of friends shouts when everything goes wrong and everyone laughs. The repository and site addresses still use the old name, and so do the worlds and backups you already have: nothing of yours is renamed.

> **Em português (amigos):** [terracraft.thales-salata.dev](https://terracraft.thales-salata.dev/) · [server/JOIN-GUIDE-PTBR.md](server/JOIN-GUIDE-PTBR.md)

## Download (Windows, no GitHub login)

| Role | Package | Entry point |
| :--- | :--- | :--- |
| **Player (Client)** | [**`Xablaria-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Client-Windows.zip) | `play-xablaria.bat`: checks tModLoader, mods & 3D controls, starts `Guide2Achieve.exe`, launches the game. |
| **Host (Server)** | [**`Xablaria-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/latest/download/Xablaria-Server-Windows.zip) | `server/start-server.bat`: 1-Enter Steam server with auto-backup and local dashboard (`http://127.0.0.1`). |

Every build is a [numbered release](https://github.com/Taresu/TerraCraft/releases/) (`vYEAR.MONTH.DAY.BUILD`), so you can name the version in a bug report or go back to an earlier one. These links always download the newest. Host + playing on the same PC? Grab both ZIPs.

## Quick Start

- **Players:** extract `Xablaria-Client-Windows.zip` → run **`play-xablaria.bat`** → join the host via Steam (**Join Game**, no password / no VPN).
- **Hosts:** create a `3D World` once in-game → extract `Xablaria-Server-Windows.zip` → run **`server/start-server.bat`** → press **Enter** → open the dashboard link printed in the window → shut down with **Parar e salvar** (or **`exit`**).

## Documentation

| Topic | Guide |
| :--- | :--- |
| Joining a server (players) | [docs/joining.md](docs/joining.md) · [PT-BR](server/JOIN-GUIDE-PTBR.md) |
| Hosting, dashboard, backups & tuning | [docs/hosting.md](docs/hosting.md) |
| 3D Terraria sync, controls & achievements | [docs/3d-and-achievements.md](docs/3d-and-achievements.md) |
| Repository, CI/CD & security | [docs/maintainers.md](docs/maintainers.md) |
| Name, text & artwork rules | [docs/brand.md](docs/brand.md) |

## License

Xablaria is free software under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`), the same license as Guide2Achieve. It comes with no warranty.

The license covers the code and documentation written for this project. It does not cover Terraria, tModLoader, the Workshop mods, or anyone's names, logos, and trademarks. The site fonts use the SIL Open Font License ([site/assets/fonts](site/assets/fonts)), and the Client ZIP lists its bundled libraries in `Guide2Achieve/THIRD-PARTY-NOTICES.txt`. Xablaria is an unofficial fan project, not affiliated with Re-Logic, the tModLoader team, Mojang, or Microsoft.

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Credits

- **Logo artwork:** made with Google Gemini for this project
- **[3D Terraria (`TerraVoxel`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527)** by [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431) ([changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527))
- **[Steam Achievement Fix](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176)** by [K0bus](https://steamcommunity.com/id/ik0bus) and [creosote bush](https://steamcommunity.com/id/oli_h)
- **[Guide2Achieve](https://github.com/Taresu/Guide2Achieve)** by [Taresu](https://github.com/Taresu)
- **[tModLoader](https://store.steampowered.com/app/1281930/tModLoader/)** ([GitHub](https://github.com/tModLoader/tModLoader)) by the tModLoader Team, and **[Terraria](https://store.steampowered.com/app/105600/Terraria/)** by Re-Logic
