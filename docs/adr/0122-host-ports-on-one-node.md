# 0122 — One node needs no load balancer: the Gateway can take host ports

**Status:** accepted · **Date:** 2026-12-31 · **Amends:** `0112`

## Context
On a VPS with one address, MetalLB's pool is the node's own IP: it announces what the node
already answers for, and has no second node to fail over to. Where the provider NATs the
public address to the machine it does not work at all, because no packet arrives for the
address in the pool.

## Decision
`cluster.loadBalancer.kind` takes a third value, `hostPort`. The platform layer then gets the
component `platform/overlays/host-port`: the Envoy Service is a ClusterIP, and Envoy's pod
holds each listener's port on the node through the EnvoyProxy's own `patch` field.
`install.sh --k3s` writes it by default. The chart's default stays `metallb`.

`externalIPs` would do the same with one field on the Service, but Kubernetes has deprecated
it (CVE-2020-8554).

## Consequences
- One node only. With several, Envoy may be scheduled away from the node that holds
  `gateway.ip`; preflight warns.
- Two pods cannot hold one port, so Envoy's strategy is `Recreate`: every rollout of it is a
  few seconds without the Gateway.
- The ports are listed twice, in the Gateway and in the component, and the component relies
  on Envoy Gateway's container name and its port + 10000 mapping. `tests/build.py` compares
  the two lists; only a live cluster shows a change of mapping, so check it when bumping
  Envoy Gateway.
- `envoy-gateway-system` enforces Pod Security `privileged` under this kind, because
  `baseline` refuses host ports. It is still audited against `restricted`.
