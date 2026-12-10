# 0120 — Drive's editor is a choice: Collabora or OnlyOffice

Status: proposed

## Context

Drive edits Office documents through a WOPI client, and the platform wired exactly one:
Collabora. Some organisations want OnlyOffice, for its OOXML fidelity and a familiar
interface. Our Drive fork already speaks to either, including thumbnails through OnlyOffice's
`/converter`.

Upstream's OnlyOffice chart (`docs`) runs only the paid Developer and Enterprise images. The
free cluster images stopped at 8.3.3 in April 2025. The only maintained free build is the
all-in-one `onlyoffice/documentserver`, which carries its own Postgres, Redis and RabbitMQ and
serves at most 20 simultaneous connections.

## Decision

- **Exactly one editor while Drive is on.** A new app-table field, `requiresOne`, refuses a
  selection with none or with both, by name. Collabora stays the default; an organisation
  switches with `apps: {collabora: false, onlyoffice: true}`.
- **Drive's editor wiring is a component per editor**, `apps/drive/with-<editor>/`, added
  through `with:`. `release.yaml` keeps only what does not depend on the editor.
- **OnlyOffice is the Community image as plain objects**, one replica, no volume and no
  platform datastores: its state is the open sessions, and they are lost with the pod.
- Its JWT is drawn once in `onlyoffice-service-tokens` and read by both ends.

## Consequences

- An organisation that picks OnlyOffice gets a cap of 20 concurrent editors. Its WOPI calls
  go to Drive only, by an `ipfilter` rule (`apps/onlyoffice/README.md`).
- A paid edition on upstream's chart is not supported. Adding it later is a new
  `apps/onlyoffice/` that keeps the same Service name, so Drive's wiring does not move.
- The per-app checks render OnlyOffice from `tests/cases/cluster-onlyoffice.yaml`, because
  `cluster-full` cannot run both editors.
