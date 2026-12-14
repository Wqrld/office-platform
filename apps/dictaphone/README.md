# Dictaphone (Transcripts)

## What runs

`transcripts.${BASE_DOMAIN}` — upload or record audio, get a transcript, push it to Docs. Off
by default (`apps: {dictaphone: true}`); it needs Meet, whose summary service transcribes
(adr/0121), and Docs.

The usual three releases (`apps/README.md`): `dictaphone-deps`, `dictaphone`,
`dictaphone-platform`.

| Workload | Image | Notes |
|---|---|---|
| backend | `lasuite/dictaphone-backend` | API, admin; migrate and createsuperuser Jobs, six CronJobs |
| celery-backend | same | queue `dictaphone-backend` |
| audio-worker-transcoding / -validation | `lasuite/dictaphone-audio-extractor` | one token each, to the backend's internal API |
| frontend | `lasuite/dictaphone-frontend` | nginx, the SPA |

## Pins

The chart is in-tree at `src/helm/dictaphone`; one git tag (`source.yaml`) pins it, and the same
tag is the three image tags in `release.yaml`. updatecli moves them together.

## The pipeline

browser → presigned PUT to `s3.${BASE_DOMAIN}` → backend → `meet-summary` (in `office-meet`,
by bearer `AI_SERVICE_API_KEY`) → WhisperX → webhook to `/api/v1.0/ai-jobs/webhook/` (PUBLIC
URL: an in-cluster http POST is redirected and lost) → Docs, by Meet's server-to-server key.

## The gaufre

Its frontend's gaufre is compiled to the French government's widget script and service list
(`LaGaufreV2` takes no override at runtime). `default.conf` (upstream's, plus one `sub_filter`)
injects `/custom/switcher.js`, which rewrites the script tag's `src` to our `/custom/gaufre.js`
and the registered `api` to `/custom/services.json`, so the built-in button works as in Docs.
Both hooks must be in place before the bundle's module script runs, hence a classic script at
the end of `<body>`. The same script hides the help menu (`.dictaphone__connected_layout_help_menu`):
its legal, documentation, FAQ and support entries are the French government's, and the mobile-app
QR popup is rendered inside it. Fix upstream: pass `widgetPath` and `apiUrl` from the backend config, and
this goes away.

## Known gaps

- **The S3 gateway is off.** The workers move audio by presigned URL, signed for the public
  bucket host, directly. Re-enable it with `s3Gateway.rules` for the in-cluster endpoint to
  confine them.
- **No Dutch.** Upstream ships `en-us` and `fr-fr` only; `nl-nl` as the language code stops the backend at boot.
- Not yet run on a cluster: the webhook path, the extractor's internal API URL
  (`/api/internal/v1.0`), the `domain_replace` rewrite is read from the code, not measured.
