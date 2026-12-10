# OnlyOffice

## What runs

`onlyoffice.${BASE_DOMAIN}`: the WOPI editor Drive embeds when an organisation picks it over
Collabora (`apps: {collabora: false, onlyoffice: true}`; docs/adr/0120). One pod of
`onlyoffice/documentserver`, the Community Edition, which runs the editor together with its
own Postgres, Redis and RabbitMQ under supervisord. Like Collabora it has no OIDC client and
never talks to Keycloak: Drive mints a WOPI access token and OnlyOffice calls back to Drive
with it. Nothing is provisioned for it on the platform's datastores.

| File | What |
|---|---|
| `deps.yaml` | `onlyoffice-jwt`, the JWT secret shared with Drive |
| `documentserver.yaml` | the Deployment and Service |
| `surround.yaml` | route, deny list, NetworkPolicy |

## Pins and forks

Image `onlyoffice/documentserver:10.0.0`, pinned in `documentserver.yaml` and bumped by
`updatecli/updatecli.d/onlyoffice.yaml`. No chart and no fork. Upstream's chart (`docs`, from
download.onlyoffice.com/charts/stable) runs only the paid Developer and Enterprise images, and
the free cluster images (`docs-docservice`, `-proxy`, `-converter`) stopped at 8.3.3 in April
2025. So two plain objects, as Meet's whisperx is.

## Install order / first admin

Drive takes exactly one editor (`requiresOne: [collabora, onlyoffice]`) and starts after it:
`configure-wopi` calls its discovery at install. Drive's wiring is `apps/drive/with-onlyoffice/`.
There is no admin console in the Community Edition.

## Gotchas

### Discovery must be fetched at the public name

OnlyOffice has no `server_name`: it writes every URL in `/hosting/discovery` from the
request's Host. Fetched at the Service, the editor URL is
`http://onlyoffice.office-onlyoffice.svc.cluster.local/hosting/wopi/...`, and that is what
the browser is told to load. Measured on prod. So Drive fetches it at
`https://onlyoffice.<domain>/hosting/discovery` (`apps/drive/with-onlyoffice/`).

### Proof keys

Drive verifies `X-WOPI-Proof` against the public key in OnlyOffice's discovery, which it
caches and refreshes every ten minutes. The entrypoint generates the key pair into
`/var/www/onlyoffice/Data` only when none is there. Without a volume, every restart made new
keys, and Drive answered every WOPI call with a 500 (`Invalid request signature`) until its
next refresh. Measured on prod. `onlyoffice-data` (1Gi) keeps them. If you lose the volume, or
on the first start, run
`kubectl -n office-drive exec deploy/drive-backend -- python manage.py trigger_wopi_configuration`,
or wait ten minutes.

### Twenty connections

The Community Edition serves at most **20 simultaneous editor connections**. That limit is
in the build, not in a setting; what the twenty-first user sees is still to be measured.
Past roughly that many concurrent editors, use Collabora, or buy a licence and run upstream's
chart (not wired here).

### Everything is in the pod, and lost with it

Postgres, Redis and RabbitMQ hold only the state of open editing sessions; the documents live
in Drive. A restart drops every open session; whether unsaved edits reach Drive first is to be
measured. Nothing here is backed up, because nothing here needs to be.
The database stays in the container: the image initialises it at build time, and an empty
volume over `/var/lib/postgresql` would hide it. The one volume holds the proof keys (below).

### Root, so PSA `baseline`

supervisord starts as root and drops each service to its own user. That fits `baseline`,
which every app namespace enforces (`apps/namespace.yaml`), and never `restricted`, which
stays on audit and warn.

### One replica

The same reason as Collabora's (`apps/collabora/README.md`, One replica): every editor of a
document must reach the pod that holds it, and the Gateway cannot hash on `WOPISrc`. Each pod
also has its own database, and the connection cap is per pod.

It is also the same at every size, so it has no `sizes/` (tests/unit/test_apps.py, `UNSIZED`):
the connection cap decides, not the head count. The resources in `documentserver.yaml` are a
first guess, to be measured.

### The JWT is shared with Drive

`onlyoffice-service-tokens` (`platform/secrets/service-tokens.yaml`) holds one key, `jwt`.
OnlyOffice reads it as `JWT_SECRET`. Drive reads it as `WOPI_ONLYOFFICE_CONVERT_JWT_SECRET`
and signs its `/converter` calls with it, which is how it renders thumbnails. Without a
matching secret, editing works but every thumbnail fails. To rotate it, delete the Secret and
restart both.

### WOPI calls go to Drive only

OnlyOffice 10 refuses a WOPI call to any address its `ipfilter` rules do not name, and the
default `*` does not count: `wopi egress refuses drive.<domain>: address … is not named by
services.CoAuthoring.ipfilter.rules`, and the editor shows "Access forbidden". Measured on prod.
`onlyoffice-config` (`documentserver.yaml`) names `drive.<domain>` and denies `*`, so no other
WOPI host can have documents edited here, as Collabora's alias groups do. It is mounted as
`local-production-linux.json`, which node-config reads after the `local.json` the entrypoint
rewrites on every start. A hostname works as a rule; Drive's name resolves to a public
address on prod, so the private-address filter never came into it.

### The edge deny list

`/info`, `/internal`, `/converter`, `/ConvertService.ashx`, `/coauthoring/CommandService.ashx`,
`/command` and `/example` are server-to-server or diagnostic, and are answered 403 at the
Gateway. Drive reaches `/converter` in-cluster, and `/hosting/discovery` at the public name.

## Upstream PRs

None recorded.
