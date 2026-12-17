#!/usr/bin/env python3
"""Do the `postRenderers` envFrom patches still hit exactly the workloads they should?

    ./tests/check-secrets.py [app ...]      default: every app with an envFrom patch

For an upstream chart with no `envFrom` of its own, a Flux patch adds it, and the patch's
name selector is the security boundary (`meet-backend.*` must never reach `meet-frontend`).
Against the release as helm-controller applies it: every patch matches some workload, and
every workload's first container gets exactly the envFrom of the patches that target it.
See `AGENTS.md` (Checks).
"""
from __future__ import annotations

import argparse
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import render  # noqa: E402


def _ops(patch: dict, suffix: str) -> list:
    return [op["value"] for op in render.load(patch["patch"]) if op["path"].endswith(suffix)]


def check(app: str, srcs: dict) -> list[str]:
    """Two shapes. A patch that sets `/envFrom` gives a chart with none its whole list: every
    workload gets exactly the lists of the patches that target it. A patch that appends
    (`/envFrom/-`) adds one Secret to a chart's own list: exactly the workloads it targets
    hold that Secret, and no other workload in the release does."""
    problems: list[str] = []
    docs = render.apps("medium", [app])
    for rel in (d for d in docs if d.get("kind") == "HelmRelease"):
        patches = [p for r in rel["spec"].get("postRenderers", []) for p in r["kustomize"].get("patches", [])
                   if "/envFrom" in p["patch"]]
        if not patches:
            continue
        whole = [p for p in patches if _ops(p, "/envFrom")]
        added = [p for p in patches if _ops(p, "/envFrom/-")]
        hit = [0] * len(patches)
        for d, pod, _ in render.pod_specs(render.release(rel, docs, srcs)):
            got, want, extra = pod["containers"][0].get("envFrom", []), [], []
            for i, p in enumerate(patches):
                t = p["target"]
                if re.fullmatch(t["kind"], d["kind"]) and re.fullmatch(t["name"], d["metadata"]["name"]):
                    hit[i] += 1
                    if p in whole:
                        want += _ops(p, "/envFrom")[0]
                    extra += [v for v in _ops(p, "/envFrom/-")] if p in added else []
            names = ",".join(list(e.values())[0]["name"] for e in got) or "(none)"
            ok = True
            # A CronJob no patch targets passes the comparison below with nothing, and fails nightly.
            if whole and d["kind"] == "CronJob" and not got:
                ok = False
                problems.append(f"{app}: CronJob/{d['metadata']['name']} gets no envFrom")
            if whole and got[:len(got) - len(extra)] != want:
                ok = False
                problems.append(f"{app}: {d['kind']}/{d['metadata']['name']} gets envFrom {names}, "
                                f"the patches targeting it give {want}")
            for p in added:
                for v in _ops(p, "/envFrom/-"):
                    if (v in extra) != (v in got):
                        ok = False
                        problems.append(f"{app}: {d['kind']}/{d['metadata']['name']} "
                                        f"{'lacks' if v in extra else 'holds'} {v}, which only "
                                        f"{p['target']} should get")
            print(f"{'ok  ' if ok else 'FAIL'} {d['kind']:<11} {d['metadata']['name']:<48} {names}")
        problems += [f"{app}: patch {p['target']} matches no workload — a silent no-op"
                     for p, n in zip(patches, hit, strict=True) if not n]
    return problems


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("apps", nargs="*", help="default: every app with an envFrom patch")
    args = ap.parse_args()
    apps = args.apps or [a for a in render.APPS
                         if any("/envFrom" in f.read_text()
                                for f in (render.ROOT / "apps" / a).glob("**/*.yaml"))]
    srcs = render.sources()
    problems = [p for a in apps for p in check(a, srcs)]
    return render.report(problems, "every envFrom patch hits exactly the workloads it targets",
                         "envFrom problem(s)")


if __name__ == "__main__":
    sys.exit(main())
