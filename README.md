<p align="center">
  <img src="assets/terracraft-logo.png" alt="TerraCraft" width="380">
</p>

# TerraCraft (Terraria 3D)

Everything to play and host **3D Terraria (`TerraVoxel`)** on Windows, with automatic **tModLoader** achievement tracking via [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) and a local live **Server Dashboard**.

> **Em português (amigos):** [terracraft.thales-salata.dev](https://terracraft.thales-salata.dev/) · [server/JOIN-GUIDE-PTBR.md](server/JOIN-GUIDE-PTBR.md)

## Download (Windows, no GitHub login)

| Role | Package | Entry point |
| :--- | :--- | :--- |
| **Player (Client)** | [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) | `play-terracraft.bat`: checks tModLoader, mods & 3D controls, starts `Guide2Achieve.exe`, launches the game. |
| **Host (Server)** | [**`TerraCraft-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Server-Windows.zip) | `server/start-server.bat`: 1-Enter Steam server with auto-backup and local dashboard (`http://127.0.0.1`). |

See all assets on the [`terracraft-latest` Release](https://github.com/Taresu/TerraCraft/releases/tag/terracraft-latest). Host + playing on the same PC? Grab both ZIPs.

## Quick Start

- **Players:** extract `TerraCraft-Client-Windows.zip` → run **`play-terracraft.bat`** → join the host via Steam (**Join Game**, no password / no VPN).
- **Hosts:** create a `3D World` once in-game → extract `TerraCraft-Server-Windows.zip` → run **`server/start-server.bat`** → press **Enter** → open the dashboard link printed in the window → shut down with **Parar e salvar** (or **`exit`**).

## Documentation

| Topic | Guide |
| :--- | :--- |
| Joining a server (players) | [docs/joining.md](docs/joining.md) · [PT-BR](server/JOIN-GUIDE-PTBR.md) |
| Hosting, dashboard, backups & tuning | [docs/hosting.md](docs/hosting.md) |
| 3D Terraria sync, controls & achievements | [docs/3d-and-achievements.md](docs/3d-and-achievements.md) |
| Repository, CI/CD & security | [docs/maintainers.md](docs/maintainers.md) |

## Credits

- **[3D Terraria (`TerraVoxel`)](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527)** by [Jacob1Jacob2](https://steamcommunity.com/profiles/76561198047493431) ([changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527))
- **[Steam Achievement Fix](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176)** by [K0bus](https://steamcommunity.com/id/ik0bus) and [creosote bush](https://steamcommunity.com/id/oli_h)
- **[Guide2Achieve](https://github.com/Taresu/Guide2Achieve)** by [Taresu](https://github.com/Taresu)
- **[tModLoader](https://store.steampowered.com/app/1281930/tModLoader/)** ([GitHub](https://github.com/tModLoader/tModLoader)) by the tModLoader Team, and **[Terraria](https://store.steampowered.com/app/105600/Terraria/)** by Re-Logic
