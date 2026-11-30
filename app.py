"""Acme Insurance claims lookup: a small Flask service with a page and a JSON API."""

import os
import socket

from flask import Flask, abort, jsonify, render_template, request

VERSION = "v3"
POD_NAME = os.environ.get("HOSTNAME", socket.gethostname())

# v3: claims come from the new claims API, which needs its URL configured.
CLAIMS_API_URL = os.environ.get("CLAIMS_API_URL")
if not CLAIMS_API_URL:
    raise RuntimeError(
        "CLAIMS_API_URL is not set. v3 reads claims from the new claims API; "
        "add CLAIMS_API_URL to the deployment's environment."
    )

# Fictional sample data.
CLAIMS = {
    "CLM-1001": {"policy": "AUTO-55210", "holder": "J. Rivera", "type": "Auto collision",
                 "status": "Approved", "filed": "2026-10-02", "amount": 4820},
    "CLM-1002": {"policy": "HOME-31877", "holder": "M. Chen", "type": "Water damage",
                 "status": "In review", "filed": "2026-10-19", "amount": 12650},
    "CLM-1003": {"policy": "AUTO-60442", "holder": "A. Okafor", "type": "Windshield",
                 "status": "Paid", "filed": "2026-09-27", "amount": 610},
    "CLM-1004": {"policy": "HOME-29013", "holder": "S. Patel", "type": "Storm damage",
                 "status": "Adjuster assigned", "filed": "2026-11-08", "amount": 23400},
    "CLM-1005": {"policy": "AUTO-71185", "holder": "L. Novak", "type": "Theft",
                 "status": "Submitted", "filed": "2026-11-21", "amount": 9300},
}

# v2: estimated payment dates, shown with online claim tracking.
PAYMENT_ETA = {
    "CLM-1001": "Dec 4, 2026",
    "CLM-1002": "Dec 18, 2026",
    "CLM-1003": "Paid Oct 9, 2026",
    "CLM-1004": "Jan 8, 2027",
    "CLM-1005": "Pending review",
}

app = Flask(__name__)
application = app  # S2I's gunicorn start looks for `application`


def claim_with_id(claim_id):
    return {"id": claim_id, **CLAIMS[claim_id], "eta": PAYMENT_ETA[claim_id]}


@app.route("/")
def index():
    claim_id = request.args.get("claim", "").strip().upper()
    claim = claim_with_id(claim_id) if claim_id in CLAIMS else None
    return render_template(
        "index.html",
        version=VERSION,
        pod=POD_NAME,
        query=claim_id,
        claim=claim,
        claims=[claim_with_id(c) for c in CLAIMS],
    )


@app.route("/api/claims")
def list_claims():
    return jsonify([claim_with_id(c) for c in CLAIMS])


@app.route("/api/claims/<claim_id>")
def get_claim(claim_id):
    claim_id = claim_id.upper()
    if claim_id not in CLAIMS:
        abort(404)
    return jsonify(claim_with_id(claim_id))


@app.route("/health")
def health():
    return jsonify(status="ok", version=VERSION, pod=POD_NAME, claims_api=CLAIMS_API_URL)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
