#!/usr/bin/env bash
# Publish one numbered release and refresh the permanent "terracraft-latest" links.
# Needs: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SHA, GITHUB_RUN_NUMBER, VERSION, UPSTREAM_SHA.
# Run from the folder that holds the release files.
set -euo pipefail

repo="$GITHUB_REPOSITORY"
files=(TerraCraft-Client-Windows.zip TerraCraft-Server-Windows.zip)
source_zip=Guide2Achieve-tModLoader-source.zip
short="${UPSTREAM_SHA:0:7}"
legacy=terracraft-latest

for f in "${files[@]}" "$source_zip"; do
  [[ -s "$f" ]] || { echo "Missing release file: $f" >&2; exit 1; }
done

notes="$(mktemp)"
cat > "$notes" <<NOTES
Two ready-to-use Windows packages with Guide2Achieve v${VERSION} (\`${short}\`) + \`tmodloader.patch\`:

- **Joining a server (Client):** download \`TerraCraft-Client-Windows.zip\`, extract it, and double-click \`play-terracraft.bat\` (checks tModLoader, Workshop mods, and 3D controls, starts \`Guide2Achieve.exe\`, and opens tModLoader). Includes the offline PT-BR guide at \`guide/JOIN-GUIDE-PTBR.html\`.
- **Hosting a server (Host):** download \`TerraCraft-Server-Windows.zip\`, extract it, and run \`server/start-server.bat\` (prints the link to the local control dashboard). Also grab the Client ZIP if you want Guide2Achieve on the same PC.

\`${source_zip}\` is the complete source of the bundled Guide2Achieve build (GPL-3.0-only). Built from commit ${GITHUB_SHA}.
NOTES

# A re-run of the same workflow run must not create a second release.
tag="$(gh api "repos/${repo}/releases?per_page=100" --jq "[.[] | select(.draft | not) | .tag_name | select(endswith(\".${GITHUB_RUN_NUMBER}\"))][0] // \"\"")"
if [[ -n "$tag" ]]; then
  echo "Release $tag was already published by this run."
else
  tag="v$(date -u +%Y.%m.%d).${GITHUB_RUN_NUMBER}"
  # Uploading to a draft first means nobody ever sees a release without its files.
  gh release delete "$tag" --repo "$repo" --yes > /dev/null 2>&1 || true
  gh release create "$tag" "${files[@]}" "$source_zip" --repo "$repo" --draft --target "$GITHUB_SHA" \
    --title "TerraCraft ${tag} (Guide2Achieve v${VERSION})" --notes-file "$notes"
  gh release edit "$tag" --repo "$repo" --draft=false --latest
fi

# Older copies of client.ps1 and shared links still point at the rolling release.
{
  echo "Permanent link for older TerraCraft packages. Same files as [${tag}](https://github.com/${repo}/releases/tag/${tag}); see [all versions](https://github.com/${repo}/releases)."
  echo
  cat "$notes"
} > "${notes}.legacy"
if ! gh release view "$legacy" --repo "$repo" > /dev/null 2>&1; then
  gh release create "$legacy" --repo "$repo" --target "$GITHUB_SHA" --latest=false --title "$legacy" --notes-file "${notes}.legacy"
fi
staging="$(mktemp -d)"
for f in "${files[@]}"; do
  # Upload under a temporary name and rename, so the download is missing for an instant instead of the whole upload.
  cp "$f" "${staging}/new-${f}"
  gh release upload "$legacy" "${staging}/new-${f}" --clobber --repo "$repo"
  assets="$(gh api "repos/${repo}/releases/tags/${legacy}" --jq '.assets[] | "\(.id) \(.name)"')"
  new_id="$(awk -v n="new-${f}" '$2 == n { print $1 }' <<< "$assets")"
  old_id="$(awk -v n="$f" '$2 == n { print $1 }' <<< "$assets")"
  [[ -n "$new_id" ]] || { echo "Uploaded asset not found: new-${f}" >&2; exit 1; }
  if [[ -n "$old_id" ]]; then
    gh api -X DELETE "repos/${repo}/releases/assets/${old_id}"
  fi
  gh api -X PATCH "repos/${repo}/releases/assets/${new_id}" -f name="$f" --jq .name
done
gh release edit "$legacy" --repo "$repo" --latest=false --title "TerraCraft: link permanente (${tag})" --notes-file "${notes}.legacy"
echo "Published ${tag}"
