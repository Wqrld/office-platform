# Changelog

One version covers the config and all four charts (`docs/releasing.md`). A cluster
upgrades by changing `ref.tag` in its `cluster.yaml`.

## Unreleased

- `hosts`: an app can be served under another name, `hosts: {calendars: cal, messages: mail}` (adr/0123, `docs/install.md`, Names). Without it every hostname stays as it was.
- Platform charts: `platform-app` takes one `hostname` in place of `baseDomain`, `routes[].host` and `staticFiles.host`; `platform-deps` requires `oidc.host`. Only a fork with its own app needs to change anything.
- Calendars: the home page footer shows our logo, without the French government's logo, links and licence. The old one is cached for up to 24 hours (`apps/calendars/README.md`, Gotchas).

## 2.12.0 — 2027-01-01

- Docs 6.2.0, Drive 1.4.0, Projects 1.4.0 and Messages 0.10.0, from the forks' new `office` branches. Calendars is the same code, retagged `v0.2.0-office.1`. **Back up PostgreSQL first**: Docs and Projects migrate their databases, and Docs' migration lowercases stored emails and drops duplicate invitations, so going back needs a restore.
- Docs: `NUM_PROXIES: "1"`, so anonymous throttles count per client address. The Celery probe workaround is gone; upstream's probes are cheap now.
- The forks get a nightly sync onto the latest upstream release (`forks/`, `docs/forks.md`). Pins still move only by a merged bump, which updatecli now proposes once the tag's images exist.

## 2.11.0 — 2026-12-31

- `cluster.loadBalancer.kind: hostPort`: on a single node the Gateway takes the node's own ports, without a load balancer (adr/0122). The default stays `metallb`; existing clusters do not change.
- `install.sh --k3s` now writes `hostPort`; `LB_KIND=metallb` installs MetalLB as before.

## 2.10.2 — 2026-12-23

- Docs: yhub moves from Valkey `cache` to `broker`. A cache restart dropped its consumer group and every document save failed until yhub restarted. `+info +keys` moves with it.
- Docs `v6.0.4-office.4`: yhub is unready without that consumer group, so the existing alert fires instead of saves failing unseen.

## 2.10.1 — 2026-12-17

- Dictaphone: its cleanup CronJobs get the backend's Secrets. They failed every night (`S3_DEFAULT_BUCKET_NAME` not set), so nothing was purged.

## 2.10.0 — 2026-12-17

- Keycloak operator and server 26.8.0→26.8.3, keycloak-config-cli 6.6.0 (built for 26.8).
- PostgreSQL pinned at 18.7 (was whatever the operator defaulted to).
- OpenSearch 3.8.0→3.10.1 (chart 3.11.0) and Garage 2.3.0→2.6.0. **Neither can be downgraded**: snapshot their volumes first. Garage 2.5 limits bucket lifecycle calls to owner keys.
- Forms `36b43c4`, LiveKit 1.14.1, kube-prometheus-stack 96.5.0, garage-operator 0.9.10, MetalLB chart 0.16.2, nginx 1.30.

## 2.9.11 — 2026-12-14

- Upstream bumps (updatecli): Meet 1.41.0, LiveKit 1.14.0, Collabora chart 1.3.9 / CODE 26.04.6.2.1, Forms `e8ba29e`, kube-prometheus-stack 96.2.1, blackbox 12.1.1, cloudnative-pg 0.29.1→0.30.0, garage-operator 0.9.9, Valkey 1.1.1. Forms' updatecli source now uses `git ls-remote` (`gitbranch` returns the branch name, not the commit).

## 2.9.10 — 2026-12-14

- Dictaphone: Celery's result backend (`results` on the cache, profile key `CELERY_RESULT_BACKEND`). Its default pointed at a host `redis` that does not exist, so every task from the web pod failed and validated recordings were never transcribed.
- `mediaProxy.objectstore.bucketInUrl` in `platform-app`: for an app whose media URLs already carry the bucket. Dictaphone's recordings returned 403 because the bucket was added twice.

## 2.9.9 — 2026-12-14

- Dictaphone: its help menu, with the French government's links and the mobile-app QR popup, is hidden by `apps/switcher.js`.

## 2.9.8 — 2026-12-14

- Dictaphone signs uploads for the store's own region (`AWS_DEFAULT_REGION` from the bucket Secret), not a literal `garage`: Garage rejected the scope with AuthorizationHeaderMalformed.

## 2.9.7 — 2026-12-14

## 2.9.6 — 2026-12-14

- Dictaphone: the app switcher. Its built-in gaufre listed the French government's services; nginx now injects `apps/switcher.js`, which points the built-in button at our `gaufre.js` and service list.

## 2.9.5 — 2026-12-14

- Dictaphone publishes its bucket on `s3.<domain>/dictaphone/` with CORS for its own origin (`apps/dictaphone/s3-route.yaml`), so a browser upload no longer gets a 404 on the preflight.

## 2.9.4 — 2026-12-14

- `oidc.host` in the app table: the realm client's redirect URIs follow it, not the app's name. Dictaphone's client allowed `dictaphone.` while it is served on `transcripts.`, so login failed with "Invalid parameter: redirect_uri". Its gaufre logo is now its own mark, not a placeholder.

- `staticFiles.host` in `platform-app`: the short host of the implied `static` route, for an app served under another name (Dictaphone: transcripts). Its switcher files were routed to `dictaphone.` instead.

## 2.9.3 — 2026-12-14

- Dictaphone: the right name for the SSL-redirect switch (`SECURE_SSL_REDIRECT`), so its extractor workers are not redirected to :443.

## 2.9.2 — 2026-12-14

- Dictaphone: its extractor workers' Service name is an allowed host (the backend answered them 400).

## 2.9.1 — 2026-12-14

- Dictaphone: no `nl-nl` language code (upstream has only en-us and fr-fr; the backend refused to boot).

## 2.9.0 — 2026-12-14

- Dictaphone (Transcripts) as an app, off by default (`apps: {dictaphone: true}`; needs Meet and
  Docs). It transcribes through Meet's summary service, which gets a second tenant for it
  (adr/0121). New env-name profiles `dictaphone` for the object store, cache and SMTP.

## 2.8.3 — 2026-12-13

- Faster app releases: `reconcile.retryInterval` is 20s (was 2m), so an app blocked on its
  dependencies retries soon after they are ready. Forms' worker becomes ready after its first
  successful ping (5s checks, then a file check) instead of after a 30s delay.
- Forms: pinned to `b25e206`, which can configure the gaufre. It now uses the native switcher
  through `themeCustomization.waffle`, as Docs does; `FRONTEND_JS_URL` and `switcher.js` are
  gone for Forms.
- Tests: `binding.py` fails on a pod with a duplicate volume or mount path, and on a Celery
  worker whose probe pings a node other than its `-n`.

## 2.8.2 — 2026-12-13

- Fix: Forms' Celery worker never became ready: its ping named a node the chart's probe does not.

## 2.8.1 — 2026-12-13

- Fix: Forms' migrate Job failed to install (duplicate `/tmp` volume): the chart mounts its own.

## 2.8.0 — 2026-12-13

- New app: Forms (`apps/forms/`), on by default, in the switcher with an icon of its own. Chart
  and images follow the fork's `main` by commit (`sha-<7>`), bumped by updatecli. Its Drive
  sync is off.

## 2.7.1 — 2026-12-11

- Fix: full-text search works again. Find is back on its pre-November build and held there:
  newer builds need Menshen, which no Docs release supports yet (apps/find/README.md,
  The hold). A cluster that ran 2.6–2.7 must first reverse Find's database migrations, and
  should reindex Docs afterwards (`docs/reindex-docs.yaml`).

## 2.7.0 — 2026-12-11

- `identity.theme: {name, configMap}` gives Keycloak your own login theme
  (docs/install.md, Login theme).

## 2.6.5 — 2026-12-10

- Calendars' header shows our own logo, in English (`apps/calendars/logo.svg`).
- Drive's logo is lettered in Albert Sans: Marianne is licensed to the French state only.

## 2.6.4 — 2026-12-10

- Drive's header shows our own logo, without the BETA badge (`apps/drive/theme.css`).

## 2.6.3 — 2026-12-10

- Fix: OnlyOffice keeps its WOPI proof keys on a 1Gi volume. Each restart made new keys,
  and Drive refused every edit for up to ten minutes. After upgrading, run Drive's
  `trigger_wopi_configuration` once (apps/onlyoffice/README.md, Proof keys).

## 2.6.2 — 2026-12-10

- Fix: OnlyOffice 10 refused every WOPI call to Drive ("Access forbidden") until an
  `ipfilter` rule names it. It now names `drive.<domain>` and denies every other WOPI host.

## 2.6.1 — 2026-12-10

- Fix: with OnlyOffice, Drive fetches its discovery at `onlyoffice.<domain>`. Fetched
  in-cluster, every editor URL pointed at the Service, which the browser cannot load.

## 2.6.0 — 2026-12-10

- Drive's editor is a choice: Collabora, as before, or OnlyOffice (`apps: {collabora: false,
  onlyoffice: true}`; `docs/adr/0120`). OnlyOffice is the free Community image, capped at 20
  simultaneous connections. The control plane refuses Drive with no editor or with both. A
  new app-table field, `requiresOne`, does that check. Drive's Collabora settings moved to
  `apps/drive/with-collabora/`, so what Drive applies on an existing cluster does not change.
  Nothing to set.
- Calendars and Messages, when both are on, are wired together: mailbox calendars, whose
  invitations go out from the mailbox through Messages' API instead of the relay. A new
  app-table field, `with:`, adds a component to an app only while its partner runs, so
  clusters without Messages render as before. Messages' migrate Job upserts the global
  `api_key` channel (`mailboxes:read`, `messages:send`); its key is drawn once in the new
  `messages-service-tokens`. Nothing to set.

## 2.5.11 — 2026-11-27

- Drive from the fork at `v1.1.1-office.7`: review fixes for the thumbnails and grid view.
  Enter or Space opens a focused grid card; files above 100 MB get no thumbnail.

## 2.5.10 — 2026-11-27

- Drive from the fork at `v1.1.1-office.4`: fixes office.3, whose thumbnail refresh did
  nothing with the dummy malware backend.

## 2.5.9 — 2026-11-27

- Drive from the fork at `v1.1.1-office.3`: a new upload's thumbnail shows without a page
  refresh. No migration, no value to set.

## 2.5.8 — 2026-11-26

- Drive from the fork at `v1.1.1-office.2`: upstream `v1.1.1` (from `v0.23.0`) plus the
  thumbnails and the grid view, now with arrow-key navigation between cards. Upstream brings
  link expiry and passwords on share links, leaving shared items, JSON logs, and core
  migrations `0031`–`0039`; the fork's `0040` keeps the thumbnail column earlier office tags
  added as `0031`. No value to set: the upload type and email settings upstream renamed are
  not ones this platform overrides.

## 2.5.7 — 2026-11-17

- Calendars rebuilds its chart on every fork tag (`reconcileStrategy: Revision`, as the other
  apps from git). The chart's version did not change in 2.5.6, so Flux kept the old
  templates: the backend's liveness probe asked v0.2.2 for `/__lbheartbeat__`, which it no
  longer serves, and restarted it. Prod was patched by hand before this release.

## 2.5.6 — 2026-11-17

- Calendars from the fork at `v0.2.2`: upstream `main` (scheduling emails queued in the
  worker, an Enter button in the attendee field) plus the chart as it goes upstream. The
  backend probes move to upstream's `/__heartbeat__/`, and the worker gets 600s to finish
  its tasks on shutdown instead of 30. No migration.

- Applications no longer wait for the ones they only call at runtime: Docs for Find, Meet for
  Docs and LiveKit (checked in their source: no call at startup, in migrations or in a
  probe). Only Drive still waits for Collabora, whose discovery its install Job calls. In
  2.5.5 the find → docs → meet chain was half the rollout. `apps.yaml` says which with
  `startsAfter:`; `requires:` now only switches an app on.

## 2.5.5 — 2026-11-13

- Calendars from the fork at `v0.2.1` (upstream v0.2.0 plus the chart and the non-root CI
  fix). Silent login in Calendars, Docs and Messages: on a 401 the frontend retries OIDC
  silently before showing the login page, as Drive's does.
- Valkey's probes check the port. Valkey 1.0's own log in as the `default` user, which the
  ACL turns off, so 2.5.4's new valkey-cache pod never became ready (the old one kept
  serving). Upgrading from 2.5.3 or 2.5.4 needs one command first (valkey UPGRADE.md,
  `deploymentStrategy`): `kubectl -n office-data patch deployment valkey-broker -p
  '{"spec":{"strategy":{"type":"Recreate","rollingUpdate":null}}}'`.
- Chart repositories refresh hourly, not daily: a release that bumps a chart published after
  the last daily fetch sat in `SourceNotReady` until the next one.
- Prometheus keeps Flux's reconcile durations (`gotk_reconcile_duration_seconds`, per
  object), so a slow rollout shows where its time went.
- Each application's chart source is in its own layer (`apps/<app>/source.yaml`), applied
  with its release. From the control plane, a bumped chart reached every app before the
  layers did, so each bumped app upgraded twice — first the new chart with the old values
  (2.5.4: Meet 1.37's chart on 1.36.3 images), then again — and ignored `dependsOn`. The
  existing GitRepositories are adopted in place (Helm keeps them, the layer takes them over);
  no migration. The weekly updatecli PR no longer regenerates the goldens: no pin it moves is
  in them any more.

## 2.5.4 — 2026-11-13

- Upstream bumps: Meet 1.37.0, Find `main@89768a4`, Collabora chart 1.3.8,
  external-secrets 2.15.0, garage-operator 0.9.0, kube-prometheus-stack 93.3.0, blackbox
  exporter 11.21.3, valkey chart 1.0.0. Valkey 1.0 renames `valkeyConfig` to `extraConfig`
  and `dataStorage` to `persistence`; the PVC name is unchanged, so the broker keeps its
  data. The broker's pod is replaced rather than rolled (one short broker outage on
  upgrade, its volume is ReadWriteOnce); the cache still rolls. Both pods restart once and
  now have a readiness probe.
- The weekly updatecli PR regenerates `tests/golden/`: a Meet or Find pin is rendered into
  every cluster golden, so each such bump failed the `golden files` check.

## 2.5.3 — 2026-10-31

- Docs `v6.0.4-office.3`. The fork's images are built with `PUBLISH_AS_MIT=false`, as
  upstream's are: 2.5.2's frontend left out the BlockNote XL packages, so export offered only
  Markdown and HTML and multi-column blocks were disabled. When a document already opens with
  its title as a heading, the export dialog's "Include document title" starts unchecked and
  presenter mode shows no generated title slide; presenter "Download PDF" prints directly
  again (in 2.5.2 its dialog opened hidden behind the presenter). On such documents,
  `?slide=N` links point one slide later than before.
## 2.5.2 — 2026-10-31

- Docs from the fork `Wqrld/docs` at `v6.0.4-office.1`: upstream `main` after 6.0.4 (the
  6.0.4 security fixes, a dedicated abilities endpoint yhub now reads, BlockNote 0.56 with
  Typst PDF export, user mentions) plus the document title in exports, with an option to
  leave it out. Chart and the four images move with one tag (`apps/docs/README.md`, The
  fork). No migration. The old `flux-system/suitenumerique-docs` GitRepository stays behind;
  delete it by hand after the upgrade.
- Find, Meet, Drive and Messages start gunicorn with `--no-control-socket`. Gunicorn 25's
  runtime control socket defaulted to `/.gunicorn` on a read-only root, and every start
  logged `Control server error`. Nothing used it: Kubernetes manages the workers.

## 2.5.1 — 2026-10-25

- Upstream bumps: Docs 6.0.3, Meet 1.36.3, Find `main@bb2aa09`, LiveKit server 1.13.11,
  Collabora chart 1.3.7 with CODE 26.04.5.2.1, external-secrets 2.14.0,
  kube-prometheus-stack 92.13.1, blackbox exporter 11.20.2. Mostly security fixes. Docs'
  yhub schema job runs again on the upgrade (6.0.2 adds a table). Meet 1.36 would let any
  signed-in participant start a transcript; it stays limited to room admins and owners.

## 2.5.0 — 2026-10-19

- ⚠️ Monitoring, on by default (`docs/adr/0119`). Upgrading installs Prometheus,
  Alertmanager, kube-state-metrics and a blackbox exporter in `office-monitoring` unless
  `cluster.yaml` sets `monitoring.mode: none`. They alert, by email to `monitoring.email`,
  on a crash-looping pod, a workload with no available replica, a Service with no ready
  endpoint, a public host that does not answer below 500, a node condition, a degraded
  Longhorn volume, a full volume, and a certificate within 14 days of expiry. Measured on a
  ~50-pod cluster: about 1,100 series, 120 Mi and 0.02 cores in use; 176 Mi and 30m
  requested, plus 6 Gi of volumes. A cluster that already runs a Prometheus operator must
  choose `mode: external` (the rules and probes only) or remove its operator first:
  `preflight.py` refuses otherwise. `preflight.py` also warns when a Longhorn node's
  kubelet has no graceful shutdown.
- The Valkey instances and OpenSearch correct drift: a hand-scaled or hand-edited
  datastore is put back, and Flux reports it.

## 2.4.0 — 2026-10-12

- ⚠️ Docs 6.0.0: the collaboration server is yhub (`docs/adr/0118`). The editor's websocket
  and document routes go to it; the `y-provider` only converts. Before this release reaches a
  cluster, do the steps in `apps/docs/README.md` (Upgrade to 6.0.0): the `yhub` database and
  its keys come with it. Documents must be migrated before `SOFT_MIGRATION` is turned off, or
  they open empty. Valkey's `docs` user gets `+info +keys` on the `cache` instance for yhub.
- Checks: `startup.py` knows that a Role letting a release create a Secret produces the
  Secret it names, as the chart's JWT job does.
- Maintenance: nothing a cluster applies changes. `measure.py` now counts Drive's and
  Meet's CronJobs, which it missed before, so its totals rise (small: 2270m / 16544Mi for
  the apps). Every script takes `--help`; `release.sh` runs on macOS; the label domain
  stays as it is (`docs/adr/0117`).

## 2.3.4 — 2026-10-08

- Security: read-only root filesystems for Docs, Drive, Meet, Find, Calendars (not
  caldav), the LiveKit server and Messages' backend, as mijn-bureau runs the same images.
  Each gets an emptyDir at /tmp; Calendars' Caddy also at its two XDG directories.
  Calendars' backend and frontend state `runAsUser: 1001`, so an upstream image runs
  non-root too.
- Security: read-only root filesystems for the rest of the apps too: Messages' frontend,
  MTA and MPA, Projects, Calendars' caldav, Meet's whisperx, LiveKit egress, the Keycloak
  operator and Garage. Still writable: Collabora, Keycloak, OpenSearch.

## 2.3.3 — 2026-10-08

- Security: every response carries HSTS (1 year) and `X-Content-Type-Options: nosniff`;
  realm passwords need 12 characters, not the username or email, and not one of the last
  3 (checked at the next change); app pods no longer mount a Kubernetes API token.
- Security: every app pod except Collabora now meets Pod Security `restricted`. Meet and
  Find drop all capabilities and run non-root; Calendars' caldav runs as `www-data`
  instead of root; OpenSearch has no root `chown` initContainer.
- Fix: Docs' full-text search returned 401 once the user had gone 30 minutes without a
  search, until they logged in again. The Keycloak session (SSO idle timeout and max
  lifespan) now lasts 12 hours, as long as the Docs session (`docs/adr/0116`).

## 2.3.2 — 2026-10-07

- Fix: upgrading `platform-tenants` failed on the `realm-<hash>` Job whenever only the chart
  version changed, since a Job's template is immutable (2.3.1 stalled on it). The realm and
  OpenSearch Job names now hash their whole input and the chart version, so each release
  runs them afresh.

## 2.3.1 — 2026-10-07

- Upstream bumps: Meet v1.34.0, Docs v5.7.0, Keycloak operator 26.8.0, garage-operator
  0.8.2, external-secrets 2.12.0, cloudnative-pg 0.29.1, Collabora 1.3.5, livekit-server
  v1.13.9, egress v1.15.0.
- updatecli writes valid pins: multi-line targets no longer insert a literal `\n`, and
  Find's pin tracks main's HEAD commit instead of a branch name.

## 2.3.0 — 2026-10-07

- **Breaking: a release is a git tag; there is no registry** (`docs/adr/0114`). The control
  plane reads the config and the platform charts from this repository at `v<version>`.
  `registry: {url, pullSecret}` is replaced by `source: {url, secretRef}`, which defaults
  to the public repository; in `cluster.yaml` the `platform` OCIRepository becomes a
  GitRepository and the HelmRelease takes `chart.spec` from it (`examples/cluster.yaml`).
  `install.sh` takes `SOURCE_URL`/`SOURCE_SECRET` instead of `REGISTRY`/`HARBOR_*`.

- Test cases and goldens use `example.org` and documentation addresses; `cluster-prod` and
  `cluster-demo` are now `cluster-default` and `cluster-small`.
- **Tenants phase 2:** `platform-tenants` alone provisions each app's database, role, cache
  users, OIDC client Secret and bucket grant; the 197 hand-written objects leave the
  Kustomizations, all `prune: disabled`. keycloak-config-cli owns the realm through a
  `realm-<hash>` Job (`platform/identity/README.md`, first rollout on a live realm), and an
  `opensearch-security-<hash>` Job owns OpenSearch's users and roles.
- `charts/control-plane/apps.yaml` is the one per-app registry: what each app is provisioned
  and whether it is on by default.
- Surrounds: `routes[].host` defaults to the app, `staticFiles.enabled` implies the `/custom`
  route; one shared no-PDB size file for `small` and `medium`.
- Identity: email is admin-only in the realm's user profile.

## 2.2.14 — 2026-10-04
- `gateway.extraCertificates`: serve hosts routed outside the platform on the shared Gateway.

## 2.2.13 — 2026-10-04
- Apps watch their sizes ConfigMaps, so a release lands whole.

## 2.2.12 — 2026-10-04
- Celery workers: no readiness probe, liveness every 5 minutes.

## 2.2.6 – 2.2.11 — 2026-10-03
- Drive: document thumbnails and a grid view in the explorer (fork `v0.23.0-office.1`–`.6`).
- Each app's Celery keys are prefixed on the shared broker.

## 2.2.5 — 2026-10-02
- Calendars is charted from the fork's git tag, like Projects and Messages.

## 2.2.0 – 2.2.4 — 2026-09-30
- New app: Messages (off by default), with an inbound MTA through the Gateway.
- Fixes: Valkey ACLs for Messages, backend user and liveness path, the MX certificate.

## 2.1.0 – 2.1.1 — 2026-09-27
- New app: Projects. `install.sh` for a fresh VPS (`--k3s`) or an existing cluster.
- Gateway controller, cert-manager and MetalLB are optional layers the platform can install
  (`docs/adr/0112`).

## 2.0.0 – 2.0.1 — 2026-09-16
- One repository and one organisation file: the `control-plane` chart renders a whole
  cluster from `examples/cluster.yaml`. Meet and LiveKit added.
- Pins come from `appVersion`; every object is kept on uninstall; Helm does not wait.
