# Gallery template

To add a new client gallery:

1. Upload photos to Cloudinary into folder `photos/<client-slug>/`
2. Copy `photos/_template/` to `photos/<client-slug>/`
3. Edit `photos/<client-slug>/manifest.json` (see fields below)
4. From the repo root, run `./photos/render.sh <client-slug>` to fill the OG/Twitter meta tags from the manifest
5. `git commit -am "add <client-slug> gallery"` → `git push`
6. Live at `https://photos.ogarocious.com/<client-slug>/` in ~30 seconds

## manifest.json fields

| Field | Required | What it does |
|---|---|---|
| `title` | yes | Shown in the page header, the browser tab, and link-preview cards |
| `subtitle` | no | Secondary line under the title (event, session type) |
| `description` | yes | One sentence used in link-preview cards (iMessage, Slack, WhatsApp). Keep under ~120 chars |
| `date` | no | Shown next to the subtitle |
| `slug` | yes | Used as the zip filename for download-all |
| `cloud_name` | yes | Your Cloudinary cloud name (same every gallery) |
| `folder` | yes | Cloudinary folder path (`photos/<client-slug>`). Empty string if photos live at root |
| `cover` | no | A photo `id` (from the `photos` array, or any other Cloudinary `public_id`). Used as the link-preview image. If omitted, defaults to the first photo |
| `sets` | no | Array of `{key, label}`. If present, renders filter chips above the grid |
| `photos` | yes | Array of `{id, filename, alt, sets?}`. `id` is the Cloudinary `public_id` (filename without extension). `sets` is an array of set `key`s this photo belongs to |

## What you get

- Cloudinary-hosted thumbnails (auto-format, auto-quality, 600×600 subject-aware crop)
- Click → lightbox with full-size (max 2400px wide, auto format)
- Per-photo download (original file, forced download via `fl_attachment`)
- Download-all as a client-side zip (JSZip, works up to a few hundred photos). Respects the active filter — e.g. zip only the Favorites, or zip only the Portraits set
- Favoriting (localStorage per gallery)
- Set/collection filter chips (if `sets` defined in the manifest)
- Keyboard nav in lightbox (arrows + Esc)
- Mobile-friendly grid
- OG + Twitter Card meta for clean link previews when shared
- `noindex` robots — galleries don't appear in search. Link is the password

## Fast manifest build

From the Cloudinary CLI, list a folder and shape it for the `photos` array:

```bash
cloudinary admin resources --type upload --prefix photos/<client-slug> --max_results 500 \
  | jq '[.resources[] | {id: .public_id | split("/") | last, filename: (.public_id | split("/") | last), alt: "", sets: []}]'
```

Paste the output as the `photos` value, then hand-assign set keys in the `sets` array per photo.

## When do I re-run render.sh?

- After editing `title`, `description`, or `cover` in a manifest (OG tags are baked at render time, not fetched at view time)
- After editing the template itself (to propagate the change to every gallery)
- Running with no argument (`./photos/render.sh`) re-renders every gallery
