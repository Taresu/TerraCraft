# Maintainers Guide (Repository, Automation & Security)

## Repository structure

- `client/` — guided Windows client launcher (`play-xablaria.bat`, `client.ps1`).
- `server/` — Windows dedicated server launcher, local dashboard (`dashboard.ps1`, `dashboard.html`), defaults (`config.txt`), and PT-BR guides (`README.txt`, `JOIN-GUIDE-PTBR.md`, `JOIN-GUIDE-PTBR.html`).
- `mods/XablariaAnnouncer/` — lightweight tModLoader 1.4.4 mod that broadcasts unlocked Terraria achievements to multiplayer chat (localized per player) and highlights them in the local dashboard.
- `site/` — PT-BR friend landing page (`index.html`, `CNAME`) deployed to `https://terracraft.thales-salata.dev/` via GitHub Pages.
- `docs/` — modular English documentation (`joining.md`, `hosting.md`, `3d-and-achievements.md`, `maintainers.md`, `brand.md`).
- `tmodloader.patch` & `.guide2achieve-base` — patch and synced `Taresu/Guide2Achieve` `main` commit SHA.
- `update-guide2achieve.ps1` / `update-guide2achieve.sh` — clone (first run) and rebase the local gitignored `Guide2Achieve/` checkout onto upstream `main`.
- `tests/test-server.ps1` & `tests/test-client.ps1` — launcher and dashboard test suites (Windows PowerShell 5.1 & PowerShell 7+).
- `scripts/check_workshop_updates.py` & `.3d-terraria-state.json` — stdlib-only Steam Workshop update and changelog checker for `3856027527` and `3021379176`.
- `assets/xablaria-logo.png` — logo embedded in `README.md`, `JOIN-GUIDE-PTBR.md`, and `JOIN-GUIDE-PTBR.html`. `assets/xablaria-icon.png` is the icon in the dashboard. [brand.md](brand.md#artwork) lists every copy to replace when the art changes.

## Keeping Guide2Achieve synced locally

`Guide2Achieve/` is gitignored and managed as its own clone of `https://github.com/Taresu/Guide2Achieve.git` with a local `tmodloader` branch:

- **Windows (PowerShell):**
  ```powershell
  .\update-guide2achieve.ps1
  ```
- **Linux:**
  ```bash
  ./update-guide2achieve.sh
  ```

On first run, the script clones `main`, creates branch `tmodloader`, and applies `tmodloader.patch` with 3-way merge (`git am -3`). On subsequent runs, it fetches `origin/main` + tags, rebases `tmodloader`, checks `uv.lock`, runs tests, and regenerates `tmodloader.patch` and `.guide2achieve-base`.

> **OneDrive tip on Windows:** if `uv sync` fails with a hardlink error (`os error 396`), run with `$env:UV_LINK_MODE = 'copy'`.

## GitHub Actions workflows

- [`.github/workflows/sync-guide2achieve.yml`](../.github/workflows/sync-guide2achieve.yml) — runs every 6h, on manual dispatch, and on pushes to `tmodloader.patch`, `client/**`, `server/**`, `mods/**`, `requirements-build.txt`, or `assets/**`. Runs the `test-server.yml` checks, reapplies `tmodloader.patch` against upstream `main`, runs Linux (`xvfb`) + Windows offscreen tests, builds and attests both **`Xablaria-Client-Windows.zip`** and **`Xablaria-Server-Windows.zip`**, uploads the 30-day Actions artifact, and publishes a numbered Release (`vYEAR.MONTH.DAY.RUN`) marked as Latest, with the source of the Guide2Achieve build. The same ZIPs also replace the ones on the `terracraft-latest` Release, which older packages still link to: do not delete it. On pull requests it builds the packages as artifacts and publishes nothing. Only after publishing, it commits the new `.guide2achieve-base` and moves the `terracraft-latest` tag to the published commit, so a failed run is retried on the next schedule. Opens a GitHub Issue when any job fails.
- [`.github/workflows/watch-3d-terraria.yml`](../.github/workflows/watch-3d-terraria.yml) — checks Steam Workshop updates 3×/day (`0 */8 * * *`), opens a GitHub Issue with sanitized release notes, host checklist, and a PT-BR notice for friends, and then updates `.3d-terraria-state.json`.
- [`.github/workflows/test-server.yml`](../.github/workflows/test-server.yml) — runs `tests/test-server.ps1` and `tests/test-client.ps1` on Windows PowerShell 5.1 and PowerShell 7+, compiles `mods/XablariaAnnouncer` against a pinned tModLoader release, and runs Linux checks for Bash syntax, watcher unit tests, workflow YAML, 40-char SHA pinning, and empty `password=`.
- [`.github/workflows/deploy-pages.yml`](../.github/workflows/deploy-pages.yml) — deploys `site/` + `assets/xablaria-logo.png` to GitHub Pages (`terracraft.thales-salata.dev`) on pushes to `site/**` or `assets/xablaria-logo.png`.

### Scheduled workflows stop after 60 quiet days

GitHub [disables scheduled workflows](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows) in a public repository after 60 days without repository activity. `sync-guide2achieve.yml` and `watch-3d-terraria.yml` are affected. This repository does not work around it with artificial commits.

After a quiet period, check the **Actions** tab. If a workflow shows as disabled, select it and choose **Enable workflow**, or run:

```bash
gh workflow enable sync-guide2achieve.yml
gh workflow enable watch-3d-terraria.yml
```

### Old name in use

The project was called TerraCraft until January 2027. These places keep the old name on purpose:

- **`terracraft-latest` release:** `scripts/publish_release.sh` uploads copies of the two ZIPs there as `TerraCraft-Client-Windows.zip` and `TerraCraft-Server-Windows.zip`, because packages from before the rename download from that link. Remove the copies only when nobody uses an old package.
- **Repository links (`Taresu/TerraCraft`):** GitHub [redirects them](https://docs.github.com/en/repositories/creating-and-managing-repositories/renaming-a-repository) after a rename, as long as nobody creates a new repository with the old name. `client.ps1` accepts downloads from both names.
- **Site address (`terracraft.thales-salata.dev`):** it changes with the steps below.

### Moving the site to xablaria.thales-salata.dev

Do this after the rename is merged, in this order. The site may be offline between steps 2 and 4, so pick a time with no game planned.

1. **Verify the domain (recommended):** GitHub advises [verifying a domain](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/about-custom-domains-and-github-pages) before adding it, so nobody else can use it on GitHub Pages.
2. **GitHub first:** in **Settings → Pages → Custom domain**, enter `xablaria.thales-salata.dev` and save. Setting up DNS before this step could let someone else host a site on the subdomain.
3. **DNS:** create a `CNAME` record named `xablaria` that points to `taresu.github.io`, without the repository name. It can take up to 24 hours to spread.
4. **HTTPS:** when the site opens, turn on **Enforce HTTPS**. GitHub says it can take up to an hour to become available.
5. **Addresses in this repository:** replace `terracraft.thales-salata.dev` in `site/index.html`, `site/robots.txt`, `site/sitemap.xml`, `site/CNAME`, `mods/XablariaAnnouncer/build.txt`, `README.md`, `AGENTS.md`, and this file. Update the website and description in the repository's **About** box too.
6. **Old address:** redirect `terracraft.thales-salata.dev` to the new one at the DNS provider, if it offers redirects. Otherwise delete the `terracraft` record. Do not leave it pointing to GitHub, because an unused record could be taken over.

What to expect:

- **`site/CNAME` does not change the domain.** This repository publishes with a custom GitHub Actions workflow, and GitHub ignores the file in that case. The Pages setting decides. Keep the file in step only as a record.
- **Expect the old address to stop opening the site** after step 2. GitHub's documentation does not say how a replaced address behaves. It only says that [pointing several domains to a site](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/troubleshooting-custom-domains-and-github-pages) takes a redirect at the DNS provider, which is step 6.

Steps checked against GitHub's guide to [managing a custom domain](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site).

## Local verification before committing

- **PowerShell launchers:**
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-server.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File tests/test-client.ps1
  ```
- **Bash:** `bash -n update-guide2achieve.sh`
- **Python watcher:** `python3 -m py_compile scripts/check_workshop_updates.py` and `python3 -m unittest discover -s tests -v`
- **Guide2Achieve tests (Windows):** `$env:QT_QPA_PLATFORM = 'offscreen'; uv --directory Guide2Achieve run --locked pytest`

## Security

- **Server & dashboard protections:** Steam mode defaults to `-lobby friends` (or `-Lobby private` for invite-only), passwordless with automatic `upnp=0`; IP mode enforces a locally generated **10-character CSPRNG password** (`password.txt`) and `upnp=1`; `secure=1` (warns if disabled); port range validation (`1..65535`); newline stripping to prevent `serverconfig-3d.txt` directive injection. The local dashboard binds strictly to `127.0.0.1`, enforces constant-time CSPRNG token authentication on `/api/*`, sends a strict CSP header, and renders all log/player strings via `textContent`.
- **No secrets in Git:** `password=` emptiness in `server/config.txt` is enforced in CI; `password.txt`, `config.local.txt`, `preferences.json`, `serverconfig-3d.txt`, `logs/`, and `backups/` are gitignored.
- **Licensing:** the repository is `GPL-3.0-only`. `scripts/collect_third_party_notices.py` reads what PyInstaller bundled and writes `THIRD-PARTY-NOTICES.txt` and the license texts into the Client ZIP. The build stops if a bundled package has no license text, and warns about native files it does not recognize.
- **Vulnerability reports:** see [SECURITY.md](../SECURITY.md). Private reporting must be turned on in the repository settings.
- **Supply-chain integrity:** every GitHub Action in `.github/workflows/*.yml` is pinned to a 40-char commit SHA (enforced in CI), workflows use least-privilege per-job permissions and `persist-credentials: false` on read-only jobs, `uv` is version-pinned with `--locked` installs, PyInstaller and its dependencies are hash-pinned in `requirements-build.txt`, Dependabot proposes Action updates, and Release ZIPs carry build provenance attestations (`gh attestation verify`).
- **Prompt-injection & external-data boundaries:** `scripts/check_workshop_updates.py` allows only `https://` requests/redirects to `api.steampowered.com` and `steamcommunity.com`, caps response size, uses only locally allowlisted mod titles, strips ANSI/bidi/control sequences and neutralizes Markdown code-fence breakouts, and wraps Workshop changelog notes in explicit untrusted-data markers inside Issues.
