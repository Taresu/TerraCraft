<p align="center">
  <img src="assets/terracraft-logo.png" alt="TerraCraft" width="380">
</p>

# TerraCraft (Terraria 3D)

Everything to play and host **3D Terraria (`TerraVoxel`)** on Windows, with automatic **tModLoader** achievement tracking via [Guide2Achieve](https://github.com/Taresu/Guide2Achieve).

> **Em português (guia para amigos):** [servidor-terraria-3d/COMO-ENTRAR.md](servidor-terraria-3d/COMO-ENTRAR.md)

## Download (Windows, no GitHub login)

| Role | Package | Entry point |
| :--- | :--- | :--- |
| **Player (Client)** | [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Client-Windows.zip) | `Jogar-TerraCraft.bat` — checks tModLoader, mods & 3D controls, starts `Guide2Achieve.exe`, launches the game. |
| **Host (Server)** | [**`TerraCraft-Server-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/download/terracraft-latest/TerraCraft-Server-Windows.zip) | `servidor-terraria-3d/iniciar-3d.bat` — 1-Enter Steam server with auto-backup and pre-flight checks. |

See all assets on the [`terracraft-latest` Release](https://github.com/Taresu/TerraCraft/releases/tag/terracraft-latest). Host + playing on the same PC? Grab both ZIPs.

## Quick Start

- **Players:** extract `TerraCraft-Client-Windows.zip` → run **`Jogar-TerraCraft.bat`** → join the host via Steam (**Join Game**, no password / no VPN).
- **Hosts:** create a `3D World` once in-game → extract `TerraCraft-Server-Windows.zip` → run **`servidor-terraria-3d/iniciar-3d.bat`** → press **Enter** → shut down with **`exit`**.

## Documentation

| Topic | Guide |
| :--- | :--- |
| Joining a server (players) | [docs/joining.md](docs/joining.md) · [PT-BR](servidor-terraria-3d/COMO-ENTRAR.md) |
| Hosting, backups & tuning | [docs/hosting.md](docs/hosting.md) |
| 3D Terraria sync, controls & achievements | [docs/3d-and-achievements.md](docs/3d-and-achievements.md) |
| Repository, CI/CD & security | [docs/maintainers.md](docs/maintainers.md) |
