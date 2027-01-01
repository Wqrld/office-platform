# 0123 — An app's name under the domain is the organisation's choice

**Status:** accepted · **Date:** 2027-01-01

## Context
An organisation chose only `domain`; `calendars.` and `messages.` were written out in the app
table and again in every manifest, so one that wanted `cal.` or `mail.` needed a fork.

## Decision
`hosts: {<app>: <label>}` in the values, over each app's `host` in `apps.yaml`. The control
plane decides the names in one helper (`platform.hosts`) and hands them out as full hostnames,
`HOST_<APP>` in `cluster-vars`; manifests use those and never `<app>.${BASE_DOMAIN}`. The
platform charts take a full hostname and have no default, so an app that forgets it fails to
render instead of answering to the wrong name.

Full hostnames, not labels: substitution is on the YAML text, where a label like `on` or `1`
would be read as a boolean or a number.

`id`, `s3`, `mx` and `turn` are not apps and stay fixed. `id` is the issuer inside every token,
and `mx` must match a PTR record. A name must be one label under `domain`, which keeps one
wildcard record enough.

## Consequences
- Two apps cannot share a name even when one is off, or enabling it later would fail.
- A rename after install drops the old name, with no redirect: it would need the old name kept
  on the certificate and in DNS, for links that `docs/install.md` says to settle first.
- `tests/cases/cluster-renamed.yaml` renames every app and `tests/build.py` fails on a default
  name that survives, so a hardcoded one cannot come back.
