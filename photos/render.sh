#!/usr/bin/env bash
#
# photos/render.sh — fill the OG/Twitter/canonical placeholders in a gallery's
# index.html from its manifest.json. Run after creating a new gallery or after
# changing title / description / cover in a manifest.
#
# Usage:
#   photos/render.sh                 # render every gallery under photos/
#   photos/render.sh <slug>          # render just photos/<slug>/
#
# Requires: jq
#
# Why: iMessage, Slack, WhatsApp, Discord link unfurlers are static HTML
# scrapers. They don't run JS. OG tags MUST be in the shipped HTML, so we
# do a build step that substitutes the manifest values into the template
# placeholders at commit time rather than at view time.

set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "error: jq is required (brew install jq)" >&2
  exit 1
fi

script_dir="$(cd "$(dirname "$0")" && pwd)"
template="$script_dir/_template/index.html"
site_origin="https://photos.ogarocious.com"

render_one() {
  local slug="$1"
  local dir="$script_dir/$slug"
  local manifest="$dir/manifest.json"
  local out="$dir/index.html"

  if [[ ! -f "$manifest" ]]; then
    echo "skip $slug (no manifest.json)"
    return
  fi

  local title desc date cloud folder cover canonical cover_url
  title=$(jq -r '.title // ""' "$manifest")
  desc=$(jq -r '.description // (.subtitle // "") + (if .date then " · " + .date else "" end)' "$manifest")
  cloud=$(jq -r '.cloud_name // ""' "$manifest")
  folder=$(jq -r '.folder // "" | sub("^/"; "") | sub("/$"; "")' "$manifest")
  cover=$(jq -r '.cover // (.photos[0].id // "")' "$manifest")
  canonical="$site_origin/$slug/"

  if [[ -n "$cover" && -n "$cloud" ]]; then
    if [[ -n "$folder" ]]; then
      cover_url="https://res.cloudinary.com/$cloud/image/upload/c_fill,g_auto,w_1200,h_630,f_jpg,q_auto/$folder/$cover"
    else
      cover_url="https://res.cloudinary.com/$cloud/image/upload/c_fill,g_auto,w_1200,h_630,f_jpg,q_auto/$cover"
    fi
  else
    cover_url="$site_origin/_shared/og-default.png"
  fi

  # Escape for sed. These values can contain slashes (URLs), so use a pipe delim.
  local safe_title safe_desc safe_canonical safe_cover
  safe_title=$(printf '%s' "$title"     | sed -e 's/[|&]/\\&/g')
  safe_desc=$(printf '%s' "$desc"       | sed -e 's/[|&]/\\&/g')
  safe_canonical=$(printf '%s' "$canonical" | sed -e 's/[|&]/\\&/g')
  safe_cover=$(printf '%s' "$cover_url" | sed -e 's/[|&]/\\&/g')

  cp "$template" "$out"
  # BSD sed (macOS) needs -i ''.
  sed -i '' \
    -e "s|{{TITLE}}|$safe_title|g" \
    -e "s|{{DESCRIPTION}}|$safe_desc|g" \
    -e "s|{{CANONICAL_URL}}|$safe_canonical|g" \
    -e "s|{{COVER_URL}}|$safe_cover|g" \
    "$out"

  echo "rendered $slug (cover: $(basename "$cover_url"))"
}

if [[ $# -eq 1 ]]; then
  render_one "$1"
else
  for dir in "$script_dir"/*/; do
    slug=$(basename "$dir")
    # skip underscore-prefixed meta folders and the root assets
    [[ "$slug" == _* ]] && continue
    render_one "$slug"
  done
fi
