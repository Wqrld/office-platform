{{/* The application table, charts/control-plane/apps.yaml. */}}
{{- define "platform.apps" -}}
{{ .Files.Get "apps.yaml" }}
{{- end }}

{{/*
The apps this cluster runs, sorted by name: every app switched on — by the values, or by
its `default` in the table when the values do not name it — plus every internal app
something switched on requires. Of an app's `requiresOne`, exactly one must be on. Refuses a name the table does not have or an internal app
(the schema only knows the values are booleans), and a selection whose dependencies are
off, by name, so the failure is a message on the HelmRelease and not a Job that retries
against a Service that does not exist.
*/}}
{{- define "platform.enabledApps" -}}
{{- $table := include "platform.apps" . | fromYaml }}
{{- range $name, $_ := .Values.apps }}
  {{- if not (hasKey $table $name) }}{{ fail (printf "apps.%s is not an application: charts/control-plane/apps.yaml lists them" $name) }}
  {{- else if (index $table $name).internal }}{{ fail (printf "apps.%s is not chosen: it runs when something that requires it does" $name) }}{{ end }}
{{- end }}
{{- $on := list }}
{{- range $name, $app := $table }}
  {{- $want := ternary (index $.Values.apps $name) $app.default (hasKey $.Values.apps $name) }}
  {{- if and (not $app.internal) $want }}{{ $on = append $on $name }}{{ end }}
{{- end }}
{{- range $name, $app := $table }}
  {{- if has $name $on }}
    {{- range $app.requires }}
      {{- if (index $table .).internal }}{{ $on = append $on . }}
      {{- else if not (has . $on) }}{{ fail (printf "apps.%s needs apps.%s, which is off" $name .) }}{{ end }}
    {{- end }}
    {{- with $app.requiresOne }}
      {{- $n := 0 }}{{ range . }}{{ if has . $on }}{{ $n = add1 $n }}{{ end }}{{ end }}
      {{- $names := printf "apps.%s" (join ", apps." .) }}
      {{- if eq $n 0 }}{{ fail (printf "apps.%s needs one of %s, and all are off" $name $names) }}
      {{- else if gt $n 1 }}{{ fail (printf "apps.%s takes one of %s: turn the others off" $name $names) }}{{ end }}
    {{- end }}
  {{- end }}
{{- end }}
{{- range $name, $_ := $table }}{{ if has $name $on }}- {{ $name }}
{{ end }}{{ end }}
{{- end }}

{{/*
One Flux Kustomization. Every layer is the same shape — pruned, health-gated, substituted
from cluster-vars — so the shape is written once.
  name, path, components (list), dependsOn (list of names), substitute (map), root,
  keep (default true; see platform.metadata — false for what is emitted conditionally,
  because Helm honours `keep` on upgrades too and would leave a switched-off app running)
*/}}
{{- define "platform.kustomization" -}}
{{- $r := .root.Values.reconcile }}
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: {{ .name }}
  namespace: flux-system
  {{- if ne .keep false }}
  annotations: {helm.sh/resource-policy: keep}
  {{- end }}
spec:
  interval: {{ $r.interval }}
  retryInterval: {{ $r.retryInterval }}
  timeout: {{ $r.timeout }}
  prune: true
  wait: true
  sourceRef: {kind: GitRepository, name: office-config}
  path: {{ .path }}
  {{- with .components }}
  components: {{ toJson . }}
  {{- end }}
  {{- with .dependsOn }}
  dependsOn:
    {{- range . }}
    - {name: {{ . }}}
    {{- end }}
  {{- end }}
  postBuild:
    {{- with .substitute }}
    substitute: {{ toJson . }}
    {{- end }}
    substituteFrom: [{kind: ConfigMap, name: cluster-vars}]
{{- end }}


{{/*
Every app's full hostname, as a map: the name `hosts` gives it, or its `host` in the table,
under the domain. The one place a name is decided (adr/0123); the manifests read it as
HOST_<APP>. Apps that are off are in it too: a name taken twice is refused now rather than
on the day the second app is switched on.
*/}}
{{- define "platform.hosts" -}}
{{- $table := include "platform.apps" . | fromYaml }}
{{- range $name, $_ := .Values.hosts }}
  {{- if not (hasKey $table $name) }}{{ fail (printf "hosts.%s is not an application: charts/control-plane/apps.yaml lists them" $name) }}{{ end }}
{{- end }}
{{- $taken := dict "id" "the platform" "s3" "the platform" "mx" "the platform" "turn" "the platform" }}
{{- range $name, $app := $table }}
  {{- $host := index $.Values.hosts $name | default $app.host }}
  {{- with index $taken $host }}{{ fail (printf "hosts: %s cannot be %s.%s, which is taken by %s" $name $host $.Values.domain .) }}{{ end }}
  {{- $_ := set $taken $host $name }}
{{ $name }}: {{ printf "%s.%s" $host $.Values.domain }}
{{- end }}
{{- end }}

{{/*
Every hostname this cluster serves, as a JSON list: the identity provider, the published
object store when the platform runs it, and each enabled app's host. Substituted whole
into the Certificate's `dnsNames` (platform/gateway/certificate.yaml) — Flux substitutes on
the YAML text, so a variable can stand in for a list, which is what lets the SAN list
follow the selection when a Kustomization cannot drop a list item.
*/}}
{{- define "platform.tlsHosts" -}}
{{- $hosts := include "platform.hosts" . | fromYaml }}
{{- $fqdn := list (printf "id.%s" .Values.domain) }}
{{- if eq .Values.objectStore.mode "garage" }}{{ $fqdn = append $fqdn (printf "s3.%s" .Values.domain) }}{{ end }}
{{- range include "platform.enabledApps" . | fromYamlArray }}{{ $fqdn = append $fqdn (index $hosts .) }}{{ end }}
{{- $fqdn | toJson }}
{{- end }}

{{/*
What the blackbox exporter probes (monitoring/probes.yaml): every host above at its root,
as JSON, so the Probe's target list follows the selection the way the SAN list does.
*/}}
{{- define "platform.probeTargets" -}}
{{- $urls := list }}
{{- range include "platform.tlsHosts" . | fromJsonArray }}{{ $urls = append $urls (printf "https://%s/" .) }}{{ end }}
{{- $urls | toJson }}
{{- end }}

{{/*
`monitoring.mode`, refusing an `email` that mode would ignore: under external the
cluster's own Alertmanager routes alerts, so an address here would deliver nothing.
*/}}
{{- define "platform.monitoringMode" -}}
{{- $m := .Values.monitoring }}
{{- if and (eq $m.mode "external") $m.email }}{{ fail "monitoring.email is set, but under mode: external the cluster's own Alertmanager routes alerts; remove it" }}{{ end }}
{{- $m.mode }}
{{- end }}

{{/*
The Gateway's certificateRefs as JSON: office-tls, then `gateway.extraCertificates`.
*/}}
{{- define "platform.gatewayCerts" -}}
{{- $refs := list }}
{{- range prepend .Values.gateway.extraCertificates "office-tls" | uniq }}{{ $refs = append $refs (dict "kind" "Secret" "name" .) }}{{ end }}
{{- $refs | toJson }}
{{- end }}

{{/*
The service list every app switcher shows, as one line of JSON in the lagaufre widget's
schema — `{services: [{name, url, logo, maturity}]}`: each enabled app's `switcher` entry
from the table, by name, then the account page. Substituted into `apps/services.yaml`
(see its note on the newline) and served by every app as /custom/services.json.
Account has no logo on purpose: the widget renders a first letter, and a data: URI is the
one thing this value must not carry through YAML quoting twice.
*/}}
{{- define "platform.servicesJson" -}}
{{- $table := include "platform.apps" . | fromYaml }}
{{- $hosts := include "platform.hosts" . | fromYaml }}
{{- $services := list }}
{{- range $name := include "platform.enabledApps" . | fromYamlArray }}
  {{- with (index $table $name).switcher }}
    {{- $url := printf "https://%s" (index $hosts $name) }}
    {{- $services = append $services (dict "name" .name "url" $url "logo" (printf "%s%s" $url .logo) "maturity" .maturity) }}
  {{- end }}
{{- end }}
{{- $services = append $services (dict "name" "Account" "url" (printf "https://id.%s/realms/office/account" .Values.domain) "maturity" "stable") }}
{{- dict "services" $services | toJson }}
{{- end }}

{{/*
What the platform provisions per application, as one line of JSON: every app in the table,
enabled or not (a disabled app keeps its data, adr/0107), with only the fields
platform-tenants reads, and the hostname its OIDC client redirects to. Substituted whole
into platform/tenants.yaml's `apps:` — a one-line value starting with `{` is read back as a
map, which is what it is here for.
*/}}
{{- define "platform.tenantsJson" -}}
{{- $out := dict }}
{{- $hosts := include "platform.hosts" . | fromYaml }}
{{- range $name, $app := include "platform.apps" . | fromYaml }}
  {{- with $app.oidc }}{{ $_ := set . "hostname" (index $hosts $name) }}{{ end }}
  {{- $_ := set $out $name (pick $app "postgres" "cache" "acl" "oidc" "search" "bucket") }}
{{- end }}
{{- $out | toJson }}
{{- end }}

{{/*
The annotations that pin a LoadBalancer Service to an address, as a JSON map substituted
whole (like TLS_HOSTS): MetalLB's, or none when the cluster's own provider allocates.
*/}}
{{- define "platform.lbAnnotations" -}}
{{- $root := index . 0 }}{{ $ip := index . 1 }}
{{- if eq $root.Values.cluster.loadBalancer.kind "metallb" }}{{ dict "metallb.universe.tf/loadBalancerIPs" $ip | toJson }}{{ else }}{}{{ end }}
{{- end }}

{{/*
The cluster services this cluster installs itself — directories under cluster/; empty
when the cluster brings its own.
*/}}
{{- define "platform.clusterServices" -}}
{{- $c := .Values.cluster }}
{{- if and $c.loadBalancer.install (ne $c.loadBalancer.kind "metallb") }}{{ fail "cluster.loadBalancer.install is on, but only kind: metallb can be installed" }}{{ end }}
{{- if and $c.loadBalancer.install (not $c.loadBalancer.pool) }}{{ fail "cluster.loadBalancer.install is on, so cluster.loadBalancer.pool needs at least one address" }}{{ end }}
{{- if $c.gateway.install }}- gateway
{{ end }}
{{- if $c.loadBalancer.install }}- metallb
{{ end }}
{{- end }}

{{/*
The platform version this control plane reconciles: the platform source is pinned to its
tag, `v<version>`. appVersion, NOT .Chart.Version: helm-controller can install a chart as
`2.0.0+<revision>`, and .Chart.Version would carry that suffix into a tag that exists
nowhere. release.sh sets both to the same number.
*/}}
{{- define "platform.version" -}}
{{ .Chart.AppVersion | default .Chart.Version }}
{{- end }}

{{/*
metadata for everything this chart renders. `helm.sh/resource-policy: keep`: if this
release is ever uninstalled — and a failed first install IS an uninstall, by
helm-controller's remediation — Helm leaves these objects standing. Without it the
Kustomizations go with the release, and a deleted Kustomization with prune on garbage-
collects its whole inventory: every namespace it had adopted. That happened once.
Not on the app Kustomizations: those must go when an app is switched off.
*/}}
{{- define "platform.metadata" -}}
metadata:
  name: {{ . }}
  namespace: flux-system
  annotations: {helm.sh/resource-policy: keep}
{{- end }}
