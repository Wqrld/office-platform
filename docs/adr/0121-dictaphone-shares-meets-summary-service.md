# 0121 — Dictaphone transcribes through Meet's summary service

Status: proposed

## Context

Dictaphone (Transcripts) sends audio to a summary service and receives the transcript on a
webhook. Upstream's own service is Meet's `summary` component, in front of WhisperX. A second
WhisperX is a second model on the CPU, the heaviest thing on a cluster.

## Decision

- **One summary service, two tenants.** Dictaphone is a client of `meet-summary`; its tenant
  (own `api_key`, own webhook URL and key) is added by `apps/meet/with-dictaphone/` only when
  both apps are on. Dictaphone `requires: [meet]`, so the service is always there.
- **The tokens are `dictaphone-service-tokens`**, drawn once in the platform layer, read by
  both ends.
- **Dictaphone's Docs key is Meet's** (`meet-service-tokens.docs`), the one Docs already
  accepts, so Docs needs no change.

## Consequences

- A transcript for Dictaphone queues behind Meet's on the same worker and WhisperX.
- Rotating `summary` or `webhook` restarts Meet's summary service and Dictaphone's backend.
- The object-store, cache and SMTP spellings are three new profiles named `dictaphone`; the
  S3 JSON (`S3_BUCKET_CONFIGURATIONS`) is a literal in `apps/dictaphone/release.yaml`.
