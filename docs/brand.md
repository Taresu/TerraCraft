# Brand Guide

Rules for the name, text, and artwork of this project. They apply to the site, the README, the guides, the launchers, the mod, and release notes.

## Name and lines

| Element | Use |
| :--- | :--- |
| Name | **Xablaria**, one word, capital X. In Portuguese it is masculine: *o Xablaria*. |
| Slogan | **Xablau Experience**, the same in every language. |
| Playful line | *0% estratégia, 100% caos!* In English: *0% strategy, 100% chaos!* |
| Explaining phrase | *Terraria em 3D com seus amigos*. In English: *Terraria in 3D with your friends*. |

- The explaining phrase always appears near the name, because the name and slogan do not say what the project is.
- Page titles, meta descriptions, and the repository description stay descriptive. Jokes go in the page body.
- The old name, TerraCraft, appears only to say what the project used to be called and in the places that [maintainers.md](maintainers.md#old-name-in-use) lists.

## Where the name comes from

*Xablau* is what the group of friends behind the project shouts when everything goes wrong and everyone laughs. Xablaria joins it with Terraria.

- Explain it that way and keep it light. Leave out other meanings that the slang can have.
- Do not explain it as "cabum", to avoid confusion with an unrelated store.

## Terraria and tModLoader

- "Terraria" is never part of the mod's name, and it is always less prominent than "Xablaria". The [tModLoader terms](https://store.steampowered.com/eula/1281930_eula_0) set both conditions for mentioning Terraria when promoting a mod.
- The project is always presented as an unofficial fan project, with no link to Re-Logic, the tModLoader team, Mojang, or Microsoft. Keep that notice on the site and in the README.
- Other projects keep their real names and credits.

## Artwork

| File | Where it is used |
| :--- | :--- |
| `assets/xablaria-logo.png` (768×768) | README and friend guides |
| `assets/xablaria-icon.png` (192×192) | Server dashboard |
| `site/assets/xablaria-hero.webp` (768×768) | Site hero: the logo with its edges cut into transparent 8 px cubes, so it blends into the sky |
| `site/assets/treeline.svg` | Forest at the bottom of the hero, drawn for this project |
| `site/assets/og-xablaria.jpg` (1280×640) | Banner shown when someone shares the site link |
| `site/favicon.ico`, `site/favicon.png`, `site/apple-touch-icon.png` | Browser and phone icons |
| `mods/XablariaAnnouncer/icon.png` (80×80) | Mod icon in tModLoader |

- Use the full logo from about 200 px wide. Below that, use the X icon.
- The background is part of the picture. Do not stretch it, and do not cut it out except for the block edge in the site hero.
- Every image needs alt text in the language of its page.
- New artwork has no faces like the Creeper, no lettering that imitates the Minecraft logo, and no Terraria creatures or flying eyes.
- The logo was made with Google Gemini. Keep that credit in the README and on the site, and credit any other generated artwork the same way.

## Look and voice

The look comes from the logo: a night sky, a forest, and fire in the middle of the friends. Everything is dark, and amber marks what to press.

| Color | Hex | Use |
| :--- | :--- | :--- |
| Night | `#10152f` | Page background |
| Sky | `#182046` to `#2c4a72` | Top bar and hero, following the sky of the logo |
| Forest floor | `#0e1c28` | Alternate sections, below the tree line |
| Panel | `#182643`, border `#385480` | Boxes and cards |
| Deep | `#0a0f24` | Code, console, footer |
| Text | `#f6f1e4`, secondary `#b9c6e0` | Text |
| Amber | `#fcbf42` with text `#2a1503` | Main button, step numbers, focus |
| Ember | `#d2764f`, as text `#f29a70` | Edge of amber blocks, campfire, warnings |
| Leaf | `#a9c76a` | Small accent: online, synced |

- The site, the dashboard, and the offline guide share this palette. Status colors in the dashboard keep their meaning: green online, amber starting, red stopped.
- Text keeps a contrast of at least 4.5:1, and borders of controls at least 3:1 (WCAG 2.2 AA). Animation stops with `prefers-reduced-motion`.
- The site uses Space Grotesk for headings, Plus Jakarta Sans for text, and JetBrains Mono for code, all served from `site/assets/fonts` under the SIL Open Font License. The dashboard and the offline guide use system fonts.
- Friends come first, and things going wrong is part of the fun. Humor goes in headings and short lines. Steps, requirements, warnings, limits, and answers stay plain and exact.
- Do not invent testimonials, player counts, or features.

## What these rules do not settle

They are project choices, not legal advice. No trademark register was checked for the name or the logo.
