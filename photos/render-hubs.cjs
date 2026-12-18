#!/usr/bin/env node
// Builds client hub pages: photos/<client>/hub.json -> photos/<client>/index.html.
// A hub lists one client's galleries, newest first, each linking to /<slug>/.
// Static HTML on purpose (link unfurlers don't run JS). Run by render.sh.
//
// hub.json: { "name": "ConvivialTech", "lead": "...", "galleries": ["exmex-2026", ...] }
// Each gallery manifest can add "venue" and "date_end" (multi-day events).

const fs = require('fs');
const path = require('path');

const root = __dirname;
const origin = 'https://photos.ogarocious.com';
const template = fs.readFileSync(path.join(root, '_hub_template/index.html'), 'utf8');
const MONTHS = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];

const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function dateRange(start, end) {
  if (!start) return '';
  const [y, m, d] = start.split('-').map(Number);
  if (!d) return `${MONTHS[m - 1]} ${y}`;
  if (!end || end === start) return `${MONTHS[m - 1]} ${d}, ${y}`;
  const [y2, m2, d2] = end.split('-').map(Number);
  if (y2 !== y) return `${MONTHS[m - 1]} ${d}, ${y} – ${MONTHS[m2 - 1]} ${d2}, ${y2}`;
  if (m2 !== m) return `${MONTHS[m - 1]} ${d} – ${MONTHS[m2 - 1]} ${d2}, ${y}`;
  return `${MONTHS[m - 1]} ${d}–${d2}, ${y}`;
}

const plural = (n, word) => `${n} ${word}${n === 1 ? '' : 's'}`;

function coverUrl(g, tx) {
  const id = g.folder ? `${g.folder.replace(/^\/|\/$/g, '')}/${g.cover}` : g.cover;
  return `https://res.cloudinary.com/${g.cloud_name}/image/upload/${tx}/${id}`;
}

const ICON = {
  date: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/></svg>',
  venue: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 10c0 7-9 13-9 13S3 17 3 10a9 9 0 0 1 18 0z"/><circle cx="12" cy="10" r="3"/></svg>',
  photos: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z"/><circle cx="12" cy="13" r="4"/></svg>',
};

function renderHub(slug) {
  const hub = JSON.parse(fs.readFileSync(path.join(root, slug, 'hub.json'), 'utf8'));
  const galleries = hub.galleries.map((g) => {
    const m = JSON.parse(fs.readFileSync(path.join(root, g, 'manifest.json'), 'utf8'));
    m.slug = g;
    m.cover = m.cover || (m.photos[0] && m.photos[0].id) || '';
    return m;
  }).sort((a, b) => (b.date || '').localeCompare(a.date || ''));

  const events = galleries.map((g, i) => {
    const videos = g.photos.filter((p) => p.type === 'video').length;
    const stills = g.photos.length - videos;
    const counts = [plural(stills, 'photo'), videos ? plural(videos, 'reel') : ''].filter(Boolean).join(' · ');
    const meta = [
      g.date && `<span>${ICON.date}${esc(dateRange(g.date, g.date_end))}</span>`,
      g.venue && `<span>${ICON.venue}${esc(g.venue)}</span>`,
      `<span>${ICON.photos}${esc(counts)}</span>`,
    ].filter(Boolean).join('');
    const wide = coverUrl(g, 'c_fill,g_auto,w_1600,h_1000,f_auto,q_auto');
    const tall = coverUrl(g, 'c_fill,g_auto,w_800,h_1000,f_auto,q_auto');
    const load = i === 0 ? 'eager" fetchpriority="high' : 'lazy';
    return `    <li><a class="band" href="/${esc(g.slug)}/">
      <picture><source media="(max-width:640px)" srcset="${tall}" /><img src="${wide}" alt="" loading="${load}" decoding="async" /></picture>
      <div class="tx">
        <h2>${esc(g.title)}</h2>
        ${g.subtitle ? `<p class="sub">${esc(g.subtitle)}</p>` : ''}
        <div class="meta">${meta}</div>
        <span class="go">Open gallery <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg></span>
      </div>
    </a></li>`;
  }).join('\n');

  // Share image: newest event's cover, with the logo stamp when that gallery asks for it.
  const newest = galleries[0];
  let tx = 'c_fill,g_auto,w_1200,h_630';
  if (newest.og_logo) tx += '/l_photos:_brand:ogarocious-media-logo,w_190/e_shadow:50,co_rgb:000000,x_0,y_2/fl_layer_apply,g_south,y_28';
  tx += newest.og_logo ? '/f_jpg,q_auto' : ',f_jpg,q_auto';

  const titles = galleries.map((g) => g.title);
  const list = titles.length > 1 ? `${titles.slice(0, -1).join(', ')} and ${titles[titles.length - 1]}` : titles[0];
  const fill = {
    TITLE: `${hub.name} · Event photos by Ogarocious Media`,
    DESCRIPTION: `${list}, the full event galleries.`,
    CANONICAL_URL: `${origin}/${slug}/`,
    COVER_URL: coverUrl(newest, tx),
    NAME: hub.name,
    LEAD: hub.lead || 'Every event I’ve photographed for you, in one place. Open an event to view and download its photos.',
  };
  let html = template;
  for (const [k, v] of Object.entries(fill)) html = html.split(`{{${k}}}`).join(esc(v));
  html = html.split('{{EVENTS}}').join(events);
  fs.writeFileSync(path.join(root, slug, 'index.html'), html);
  console.log(`rendered hub ${slug} (${galleries.map((g) => g.slug).join(', ')})`);
}

const only = process.argv[2];
for (const dir of fs.readdirSync(root, { withFileTypes: true })) {
  if (!dir.isDirectory() || dir.name.startsWith('_')) continue;
  if (only && dir.name !== only) continue;
  if (fs.existsSync(path.join(root, dir.name, 'hub.json'))) renderHub(dir.name);
}
