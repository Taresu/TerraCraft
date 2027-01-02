# 3D Terraria & Achievements Reference

## 3D Terraria (`TerraVoxel`, Workshop ID `3856027527`)

Created by [**Jacob1Jacob2**](https://steamcommunity.com/profiles/76561198047493431) ([Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3856027527) · [changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527)).

- **Multiplayer status:** marked *experimental* by the author.
- **Recommended mod setup:** *standalone* mode. Officially supported utility mods are:
  - **Magic Storage**
  - **Quality of Terraria**
  - **Pixelated Backgrounds**
  - **Munchies Consumables Checklist**
  - **Begone, Evil!**
  - **Friendly NPCs Don't Die**
- **Platforms:** PC only (mobile and consoles cannot join; on Switch, the workaround is streaming via Moonlight).
- **Updates:** everyone in multiplayer must run the **exact same version**. Always review the [3D Terraria Steam Workshop changelog](https://steamcommunity.com/sharedfiles/filedetails/changelog/3856027527) before updating (check server/client compatibility, multiplayer fixes, new host Gameplay settings, and achievement coverage).

### First-time 3D controls

When entering a 3D world for the first time, these four actions have no key bound yet:

- **Free Cursor**
- **Crouch**
- **Third Person Camera**
- **3D Settings**

Go to **Settings → Controls** and click **Default** (or bind them manually). Both `play-terracraft.bat` and `start-server.bat` automatically read `input profiles.json` and warn about whichever of those four controls are still unbound.

### Multiplayer sync behavior

- **Shared (server-synced):** terrain, placed blocks/objects, doors, placed wires, player positions, creatures (movement, hits, damage, deaths, projectiles), item drops (one drop in the world — first player to reach it gets it), chests (one player at a time, as in vanilla Terraria), town NPCs, Lunar event progress, and **Magic Storage**.
- **Experimental:** shared summons and invasions.
- **Local-only (not synced across players):** liquid simulation (water/lava), wire signals (circuits/traps), and other mods' machines.

---

## Guide2Achieve + tModLoader (`tmodloader.patch`)

TerraCraft maintains a patch on top of [Taresu/Guide2Achieve](https://github.com/Taresu/Guide2Achieve) by [**Taresu**](https://github.com/Taresu) (`main` branch) that reads tModLoader's own `achievements.dat` (AES-CBC encrypted BSON) directly — showing trophies, the in-game panel, and Platinum **without requiring Steam Achievement Fix**.

- **Separate progress + Steam timestamp fallback:** tModLoader stays a separate game ("from scratch" 3D progress). Whenever an achievement is unlocked in **both** tModLoader and vanilla Terraria on Steam (e.g., via Steam Achievement Fix), Guide2Achieve automatically borrows the real Steam unlock date from `UserGameStats_<account_id>_105600.bin` when no local timestamp was recorded — without showing duplicate pop-ups in the same session.
- **How friends get it:** download [**`TerraCraft-Client-Windows.zip`**](https://github.com/Taresu/TerraCraft/releases/latest/download/TerraCraft-Client-Windows.zip) (no GitHub login needed) and run `play-terracraft.bat`, which launches `Guide2Achieve/Guide2Achieve.exe` automatically.
- **Known limitations:**
  - Platinum counts **~115 tModLoader achievements** (vs. 137 on Steam).
  - tModLoader itself stays outside the Trophy Room (the Trophy Room tracks Steam games only).
  - Mod-added achievements (`ModName/...`) are ignored.
  - Real-world gameplay verification on Windows with 3D Terraria is still pending.

---

## Xablaria Achievement Announcer (`mods/XablariaAnnouncer/`)

A tiny, custom tModLoader 1.4.4 mod included in this repository that announces unlocked Terraria achievements in real time to multiplayer chat (localized per player: `[Conquista]` / `[Achievement]`) and highlights them in gold inside the local Server Dashboard (`server/dashboard.html`).

- **Safe with 3D Terraria:** listens only to `Main.Achievements.OnAchievementCompleted`, touches zero world generation, rendering, or gameplay hooks.
- **Input checks & anti-spam:** the server validates every packet against `^[A-Za-z0-9_]{1,64}$`, checks `Language.Exists("Achievements.<Name>_Name")`, and deduplicates per player per session. It confirms that the achievement exists, not that the player really earned it, so a modified client could announce one it doesn't have.
- **Not enabled by default:** the mod is not on the Workshop, and the release ships only its source code (`mods/XablariaAnnouncer/` in `TerraCraft-Server-Windows.zip`). Chat announcements work only on servers where the host built and enabled it.
- **Building it (host):** copy `mods/XablariaAnnouncer` into `Documents\My Games\Terraria\tModLoader\ModSources\`, then open **tModLoader → Workshop → Develop Mods → Build + Reload** (tModLoader may ask for its developer tools first) and keep it enabled. Players get it from the server after confirming the download. CI compiles it against a pinned tModLoader release on every change.
- **Formerly `TerraCraftAnnouncer`:** to tModLoader the new name is a different mod. If you built the old one, turn it off in **Manage Mods** on the host before enabling this one, or every achievement is announced twice. tModLoader turns the old one off on players' PCs when they join a server without it.

---

## Steam Achievement Fix (Workshop ID `3021379176`)

Created by [**K0bus**](https://steamcommunity.com/id/ik0bus) and [**creosote bush**](https://steamcommunity.com/id/oli_h) ([Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3021379176)).

- **Purpose:** attempts to copy tModLoader achievements to vanilla Terraria on Steam when the game closes (current chat command: `/saf push`, not `/pushallachievements`), making them appear on Steam and in Guide2Achieve's Trophy Room.
- **Requirement:** because it is a mod on both sides, **everyone** connecting must have it enabled whenever the server enables it.
- **Reliability:** community reports are mixed; Guide2Achieve still displays live tModLoader trophies even without it.

---

**See also:** [Joining a server (players)](joining.md) · [Hosting guide (Windows)](hosting.md) · [Maintainers guide](maintainers.md)
