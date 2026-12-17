# n8n Workflows

Importable n8n Cloud workflows for the Ogarocious / Armature stack.

## `leads-inbox.json` — Universal lead intake

Receives POST submissions from every public form (photos.ogarocious.com, kizatx.com, learntokiz.io, wherecanwedance.com, ogarocious.com), triages spam, enriches the lead, scores it 0-100, creates a row in the Notion **📥 Leads Inbox** DB, drafts a reply in Gmail, and emails Charles a summary with the score up front.

### Flow

```
Webhook (/webhook/leads-inbox)
  └─ Spam check (honeypot `hp` + minimum fill time `dt` ms)
       ├─ true  → Silent 200 (looks fine to the bot, nothing lands in Notion)
       └─ false → Validate required fields (name ≥ 2, valid email, message ≥ 10, type present)
                       ├─ fail → 400 { ok:false, error:"missing_required_fields" }
                       └─ pass → Enrich + score + draft (Code node)
                                 → Create Leads Inbox row (Notion)
                                 → Create Gmail draft (never sent)
                                 → Email Charles summary (SMTP)
                                 → 200 { ok:true, score:N }
```

### Setup (first-time)

1. **Import** `leads-inbox.json` into n8n Cloud.
2. **Swap three credential placeholders**:
   - `REPLACE_WITH_NOTION_CRED_ID` → Notion integration with access to the `📥 Leads Inbox` DB (page `4317b9eca63b81d289f8ff9e701c275e`)
   - `REPLACE_WITH_GMAIL_CRED_ID` → Gmail OAuth2 for `charles@ogarocious.com`
   - `REPLACE_WITH_SMTP_CRED_ID` → any SMTP (iCloud+ works) for the summary email
3. **Edit the Code node `Enrich + score + draft`** — top of the file has:
   - `CALENDAR_LINK` — swap for your real 15-min booking link (currently `https://cal.com/charlesogar/15min` as a placeholder)
   - `FREE_DOMAINS` — add any other free-mail providers to classify as "Personal"
   - `BUDGET_FIT_MATRIX` — tune the shoot-type × budget-tier mapping
   - `TYPE_TEMPLATES` — tune upsells, coverage text, delivery promises per shoot type
   - `BUDGET_PHRASE` — tune the pricing language per fit tier
4. **Activate the workflow.** Copy the production webhook URL (something like `https://ogarocious.app.n8n.cloud/webhook/leads-inbox`).
5. **Verify** the URL in the form matches. On `photos/index.html` it's:
   ```js
   var WEBHOOK = (location.hostname === 'localhost' || location.hostname === '127.0.0.1')
     ? 'http://127.0.0.1:8787/webhook/leads-inbox'  // local mock
     : 'https://ogarocious.app.n8n.cloud/webhook/leads-inbox';  // production
   ```

### What gets written to the Notion row

Beyond the raw form fields, the workflow fills:

| Notion property | How it's computed |
|---|---|
| `Fit Score` | 0-100 weighted sum (budget 40 + lead time 20 + calendar 15 + email 10 + message quality 15) |
| `Budget Fit` | Lookup in `BUDGET_FIT_MATRIX[shoot_type][budget]` → Below floor / Low tier / In range / Premium |
| `Lead Time` | Days from today to `event_date` → Past date / Rush (<14d) / Normal (14-60d) / Ample (>60d) / No date |
| `Calendar` | Deferred: defaults to "Needs check" when a date is present, "No date" otherwise. Wire a Google Calendar node later to set Available / Conflict. |
| `Email Tier` | Email domain vs. `FREE_DOMAINS` → Corporate / Personal |
| `Upsells` | Lookup in `TYPE_TEMPLATES[shoot_type].upsells` |
| `Draft Reply URL` | Not set yet — Gmail node returns the draft ID; add a Notion update step later if you want the link directly on the row |

### The reply template

For each shoot type (Conference, Event, Portrait, Dance, Other) the Code node builds a plain-text + HTML reply following the Charles voice rules:
- "Hi [FirstName]," greeting
- Topic lines ("On coverage:", "On deliverables:", "On investment:")
- One natural upsell paragraph, flagged not pushed
- "Thanks in advance, / -Charles" sign-off
- No em dashes

Lands in Gmail Drafts addressed to the lead's email. **Never auto-sent.** Charles opens, tweaks, sends.

### Adding Google Calendar availability (later)

Add a Google Calendar node between `Enrich + score + draft` and `Create Leads Inbox row`:
- Resource: Event · Operation: Get Many
- Calendar: your primary
- Return All: false, Limit: 5
- Time Min: `={{$json.event_date}}T00:00:00Z`
- Time Max: `={{$json.event_date}}T23:59:59Z`

Then edit the Code node to accept the calendar result, or add a small Set node that overwrites `calendar` to `"Available"` if the result array is empty and `"Conflict"` if not. Re-score accordingly.

### Local testing

A mock webhook lives at `scratchpad/mock_webhook.py` (session-scratch; copy it in if you want it persistent). Run:
```bash
python3 mock_webhook.py 8787
```
It logs every submission to stdout + `leads-mock.log` and returns `{ok:true, spam:<bool>}`. The form auto-targets `127.0.0.1:8787` when served from localhost, so no URL swap needed during local dev.

### Spam defaults

- `hp` (honeypot): any non-empty value = spam.
- `dt`: milliseconds between modal open and submit. Under 2000 = spam.

Tune both in the `Spam check` IF node if real users start getting silently dropped.
