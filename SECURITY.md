# Security policy

## Reporting a vulnerability

Please do not publish the details in an issue, a pull request, or a discussion.

1. Open the [Security tab](https://github.com/Taresu/TerraCraft/security) and choose **Report a vulnerability**.
2. If that button is not there, private reporting is turned off. Open an issue that only says you have a security report and asks for a private channel, with no details.

It helps to include the release number (for example `v2027.01.02.37`), what an attacker can do, and the steps to reproduce it.

## Supported versions

Only the [newest release](https://github.com/Taresu/TerraCraft/releases/latest) receives fixes.

## Scope

- **In scope:** the client and server launchers, the local dashboard, the TerraCraftAnnouncer mod, `tmodloader.patch`, the workflows, the release packages, and the site.
- **Report elsewhere:** [Guide2Achieve](https://github.com/Taresu/Guide2Achieve) without the patch, tModLoader, Terraria, Steam, and Workshop mods.

## Checking a download

Each release asset shows its SHA-256 on the release page. With the GitHub CLI you can also check where it was built:

```
gh attestation verify TerraCraft-Client-Windows.zip --repo Taresu/TerraCraft
```
