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

  # "og_logo": true stamps the Ogarocious Media logo at the bottom of the share
  # image (for covers that don't already carry it). The cover file is untouched.
  local og_tx="c_fill,g_auto,w_1200,h_630"
  if [[ "$(jq -r '.og_logo // false' "$manifest")" == "true" ]]; then
    og_tx="$og_tx/l_photos:_brand:ogarocious-media-logo,w_190/e_shadow:50,co_rgb:000000,x_0,y_2/fl_layer_apply,g_south,y_28"
  fi
  if [[ "$og_tx" == */* ]]; then og_tx="$og_tx/f_jpg,q_auto"; else og_tx="$og_tx,f_jpg,q_auto"; fi

  if [[ -n "$cover" && -n "$cloud" ]]; then
    if [[ -n "$folder" ]]; then
      cover_url="https://res.cloudinary.com/$cloud/image/upload/$og_tx/$folder/$cover"
    else
      cover_url="https://res.cloudinary.com/$cloud/image/upload/$og_tx/$cover"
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

  # Back link to the client's hub page, if a photos/<client>/hub.json lists this gallery.
  local hub_link="" hub_file hub_dir hub_name
  for hub_file in "$script_dir"/*/hub.json; do
    [[ -f "$hub_file" ]] || continue
    if jq -e --arg s "$slug" '.galleries | index($s)' "$hub_file" >/dev/null; then
      hub_dir=$(basename "$(dirname "$hub_file")")
      hub_name=$(jq -r '.name' "$hub_file" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
      hub_link="<a class=\"hub-back\" href=\"/$hub_dir/\"><svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\"><path d=\"M19 12H5M11 6l-6 6 6 6\"/></svg>All $hub_name events</a>"
      break
    fi
  done

  cp "$template" "$out"
  # BSD sed (macOS) needs -i ''.
  sed -i '' \
    -e "s|{{TITLE}}|$safe_title|g" \
    -e "s|{{DESCRIPTION}}|$safe_desc|g" \
    -e "s|{{CANONICAL_URL}}|$safe_canonical|g" \
    -e "s|{{COVER_URL}}|$safe_cover|g" \
    -e "s|{{HUB_LINK}}|$hub_link|g" \
    "$out"

  echo "rendered $slug (cover: $(basename "$cover_url"))"
}

build_admin_index() {
  local admin_dir="$script_dir/admin"
  [[ -d "$admin_dir" ]] || return 0
  # Build the list in a temp file, then publish only the encrypted copy.
  # The plain list never lands in photos/, so it can't be served.
  local out
  out=$(mktemp)
  local first=1
  echo "[" > "$out"
  for dir in "$script_dir"/*/; do
    local slug
    slug=$(basename "$dir")
    [[ "$slug" == _* ]] && continue
    [[ "$slug" == "admin" ]] && continue
    local manifest="$dir/manifest.json"
    [[ -f "$manifest" ]] || continue
    [[ $first -eq 1 ]] || echo "," >> "$out"
    first=0
    jq --arg slug "$slug" '{
      slug: $slug,
      title: (.title // ""),
      subtitle: (.subtitle // ""),
      date: (.date // ""),
      cloud_name: (.cloud_name // ""),
      folder: (.folder // ""),
      cover: (.cover // (.photos[0].id // "")),
      photo_count: (.photos | length),
      set_count: ((.sets // []) | length)
    }' "$manifest" >> "$out"
  done
  echo "]" >> "$out"
  rm -f "$admin_dir/galleries.json"
  if node "$script_dir/../tools/encrypt-json.cjs" "$out" "$admin_dir/galleries.enc.json"; then
    echo "built admin/galleries.enc.json (encrypted)"
  else
    echo "skipped admin index: set the admin password first (see tools/encrypt-json.cjs)" >&2
  fi
  rm -f "$out"
}

if [[ $# -eq 1 ]]; then
  render_one "$1"
else
  for dir in "$script_dir"/*/; do
    slug=$(basename "$dir")
    # skip underscore-prefixed meta folders and the root assets
    [[ "$slug" == _* ]] && continue
    [[ "$slug" == "admin" ]] && continue
    render_one "$slug"
  done
fi

# Client hub pages (photos/<client>/hub.json) list a client's galleries.
# Rebuild them every time, since a gallery's title or cover feeds its hub.
node "$script_dir/render-hubs.cjs"

build_admin_index
