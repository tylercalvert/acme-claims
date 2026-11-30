# acme-claims

A small claims-lookup service for a fictional insurer, used to demo OpenShift. It's a Flask app with a page, a JSON API and a health endpoint, and it shows which version and pod served each request.

| Path | What it returns |
|---|---|
| `/` | Claims lookup page |
| `/api/claims`, `/api/claims/<id>` | Claims as JSON |
| `/health` | `{"status": "ok", "version": ..., "pod": ...}` for readiness and liveness probes |

## Versions

| Branch | Version | What changes |
|---|---|---|
| `main` | v1 | Baseline |
| `v2` | v2 | Online claim tracking and an estimated payment date |
| `v3-broken` | v3 | Needs a new `CLAIMS_API_URL` setting and fails at startup without it |

## Build and deploy

- **From source:** use the Red Hat Python builder image (S2I). The builder detects `requirements.txt`, installs it, and runs `app.sh`, which starts gunicorn on port 8080.
- **From the Dockerfile:** the same app, built on UBI Python 3.12, runs as a non-root user.

In the OpenShift console, use **Import from Git** with this repo's URL. From the CLI:

```bash
oc new-app python:3.12-ubi9~https://github.com/tylercalvert/acme-claims.git --name=acme-claims
oc expose service acme-claims
```

## Run locally

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/gunicorn wsgi --bind :8080
```

## Repo contents

- `k8s/project-template.yaml`: a project request template that gives every new project a quota and default limits
- `k8s/nginx-root.yaml`, `k8s/nginx-unprivileged.yaml`: an image that needs root, which the default security policy refuses, and a non-root equivalent that runs
- `scripts/`: setup, reset, rollback and traffic helpers for OpenShift Local and the Developer Sandbox
