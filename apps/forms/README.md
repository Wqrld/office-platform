# Forms

## What runs

`forms.${BASE_DOMAIN}` — forms and surveys, with a public respond page at `/f/<slug>` and
answers collected in Postgres. A third-party proposal for La Suite (`wqrld/forms`), shaped
like Drive: Django + Celery behind a static Next.js frontend.

The usual three releases (`apps/README.md`): `forms-deps`, `forms`, `forms-platform`.

| Workload | Image | Port | Notes |
|---|---|---|---|
| backend | `ghcr.io/wqrld/forms-backend` | 8000 | API, `/external_api`, admin; migrate and createsuperuser Jobs |
| celery-default | same | — | queues `celery` and `mail` (receipts, digests, exports) |
| celery-beat | same | — | the periodic tasks; one replica at every size |
| frontend | `ghcr.io/wqrld/forms-frontend` | 8080 | nginx serving the static export |

Every env name is Drive's, so `env: lasuite` covers it with no profile of its own. The
bucket holds exports only: respondents upload no files, hence no media proxy and no
`publicEndpoint`.

## Pins and forks

The chart is in-tree at `src/helm/forms`, copied from Drive's, and reaches the cluster from
the fork's own git source (`wqrld-forms`). One commit of `main` pins the chart and both
images: every push publishes `forms-{backend,frontend}:sha-<7 chars>`, and updatecli
(`updatecli/updatecli.d/forms.yaml`) moves all three together. `latest` is not used —
`policy/config/pins.rego` denies it, and a redeploy would be a different deployment.

## Install order / first admin

`forms-deps` → `forms` (migrate, then the replaced createsuperuser) → `forms-platform`. The
admin is `admin@<domain>` with the generated `DJANGO_SUPERUSER_PASSWORD` in `forms-django`,
and the same address is the OIDC identity.

## Gotchas

- **The switcher is Drive's way.** The frontend's gaufre is compiled to the French
  government's service list, so `FRONTEND_HIDE_GAUFRE` hides it and `FRONTEND_JS_URL` loads
  `/custom/switcher.js`, which mounts our button (`apps/switcher.js`, `MOUNTS.forms`) —
  check the selector after a frontend bump. The icon is `icon-forms.svg`, served beside it.
- **`DJANGO_NUM_PROXIES` is 1**: the respond endpoint's per-IP throttles read that many
  `X-Forwarded-For` entries, and the Gateway is the one proxy.
- **`/f` needs no route of its own.** The chart's `ingressRespond` exists to set framing
  headers and rate limits per ingress; the frontend's nginx sets framing itself, so it stays
  off like every Ingress here.

### Known gaps

- **Drive sync is off** (`DRIVE_INTEGRATION_ENABLED` unset). It needs Menshen's token
  exchange, an offline refresh token and a Drive action that upstream does not release yet.

## Upstream PRs

None: Forms is not a La Suite project, and the chart is the fork's own.
