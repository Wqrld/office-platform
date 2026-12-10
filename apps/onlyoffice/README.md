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

### Twenty connections

The Community Edition serves at most **20 simultaneous editor connections**. That limit is
in the build, not in a setting; what the twenty-first user sees is still to be measured.
Past roughly that many concurrent editors, use Collabora, or buy a licence and run upstream's
chart (not wired here).

### Everything is in the pod, and lost with it

Postgres, Redis and RabbitMQ hold only the state of open editing sessions; the documents live
in Drive. A restart drops every open session; whether unsaved edits reach Drive first is to be
measured. Nothing here is backed up, because nothing here needs to be.
No volume is mounted: the image initialises its database at build time, and an empty volume
over `/var/lib/postgresql` would hide it.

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

### WOPI hosts are not restricted

Collabora refuses any WOPI host outside its alias groups. OnlyOffice has no such list: WOPI
requests are not covered by the JWT, so anyone can open a document from their own WOPI host
on our editor. Private addresses are refused (the request-filtering agent's default), so it
cannot reach into the cluster. If Drive's public name resolves to a private address from
inside the cluster (a MetalLB hairpin), WOPI calls fail with a filtering error. The fix is
`ALLOW_PRIVATE_IP_ADDRESS=true`, which also opens the cluster. Measure this before you set it.

### The edge deny list

`/info`, `/internal`, `/converter`, `/ConvertService.ashx`, `/coauthoring/CommandService.ashx`,
`/command` and `/example` are server-to-server or diagnostic, and are answered 403 at the
Gateway. Drive reaches `/converter` in-cluster, and `/hosting/discovery` at the public name.

## Upstream PRs

None recorded.
