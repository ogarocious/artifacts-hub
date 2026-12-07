# Gallery template

To add a new client gallery:

1. Copy this `_template/` folder to `photos/<client-slug>/`
2. Upload photos to Cloudinary into folder `photos/<client-slug>/` (the folder path must match the `folder` field in manifest.json)
3. Edit `manifest.json`:
   - `title`, `subtitle`, `date`, `slug` → human-facing metadata
   - `cloud_name` → your Cloudinary cloud name (same value every gallery)
   - `folder` → `photos/<client-slug>` (match where you uploaded)
   - `photos` → one entry per image, `id` is the Cloudinary public_id (filename without extension)
4. `git commit -am "add <client-slug> gallery"` → `git push`
5. Live at `https://photos.ogarocious.com/<client-slug>/` in ~30 seconds

## Fast manifest build

From the Cloudinary Media Library, select the folder, use the Admin API or CLI to list:

```bash
cloudinary admin resources --type upload --prefix photos/<client-slug> --max_results 500 \
  | jq '[.resources[] | {id: .public_id | split("/") | last, filename: (.public_id | split("/") | last), alt: ""}]'
```

Paste that array as the `photos` value.

## What you get

- Cloudinary-hosted thumbnails (auto-format, auto-quality, 600×600 square-crop with face/subject-aware gravity)
- Click → lightbox with full-size (max 2400px wide, auto format)
- Per-photo download (original file, forced download via `fl_attachment`)
- "Download all" as a client-side zip (JSZip, works up to a few hundred photos)
- Favoriting (localStorage per gallery; filter the grid to favorites only)
- Keyboard nav in lightbox (arrows + Esc)
- Mobile-friendly grid
- No index, no login — link is the password. Share the URL only with the client.
