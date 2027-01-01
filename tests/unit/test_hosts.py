"""`hosts` (adr/0123): the names an organisation gives its apps, and the defaults."""
import json

import render

APPS = render.load((render.CHART / "apps.yaml").read_text())


def names(case: str) -> dict[str, str]:
    data = render.variables(render.CASES / f"{case}.yaml")
    return {app: data[f"HOST_{app.upper()}"] for app in APPS}


def test_defaults_are_the_tables():
    assert names("cluster-default") == {app: f"{a['host']}.example.org" for app, a in APPS.items()}


def test_every_app_is_renamed_everywhere_the_control_plane_says_it():
    path = render.CASES / "cluster-renamed.yaml"
    hosts = render.load(path.read_text())["hosts"]
    assert hosts.keys() == APPS.keys(), "cluster-renamed renames every app"
    got = names("cluster-renamed")
    assert got == {app: f"{h}.example.org" for app, h in hosts.items()}
    data = render.variables(path)
    on = set(got.values()) - {got["onlyoffice"]}
    assert set(json.loads(data["TLS_HOSTS"])) == on | {"id.example.org", "s3.example.org"}
    tenants = json.loads(data["TENANTS_JSON"])
    assert {a: t["oidc"]["hostname"] for a, t in tenants.items() if "oidc" in t} == \
           {a: got[a] for a, t in APPS.items() if "oidc" in t}
    urls = {s["url"] for s in json.loads(data["SERVICES_JSON"])["services"]}
    assert {f"https://{got[a]}" for a, t in APPS.items() if "switcher" in t} < urls
