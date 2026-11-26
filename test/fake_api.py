#!/usr/bin/env python3
"""A tiny fake of the Breakwater vendor API for the action's tests.

Usage: fake_api.py <port> <request log file>
Accepts only the token vapi_testtoken. Every POST body is appended to the log
as one JSON line, so the workflow can check what the CLI sent.
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

TOKEN = "vapi_testtoken"
PRODUCT = "prod_test"
log_path = sys.argv[2]


class Handler(BaseHTTPRequestHandler):
    def _send(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _authorized(self):
        if self.headers.get("Authorization") != "Bearer " + TOKEN:
            self._send(401, {"code": "unauthorized", "title": "Invalid token", "detail": "Bad API token."})
            return False
        return True

    def do_GET(self):
        if not self._authorized():
            return
        if self.path.startswith("/api/v1/vendor/repositories"):
            self._send(200, {"data": [{"id": "repo_api", "name": "api", "full_path": "acme/api"}],
                             "meta": {"total_pages": 1}})
        else:
            self._send(404, {"title": "Not found", "detail": self.path})

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length) or b"{}")
        if not self._authorized():
            return
        if self.path != "/api/v1/vendor/products/%s/releases" % PRODUCT:
            self._send(404, {"title": "Not found", "detail": self.path})
            return
        rel = body["release"]
        if rel["version"] == "1.0.0-duplicate":
            self._send(422, {"title": "Validation failed", "detail": "Version has already been taken."})
            return
        with open(log_path, "a") as f:
            f.write(json.dumps(body) + "\n")
        self._send(201, {"data": {
            "id": "rel_1", "product_id": PRODUCT, "version": rel["version"], "status": "published",
            "published_at": "2026-11-26T00:00:00Z", "incomplete": False,
            "images": [{"reference": "acme/api:" + i["tag"], "digest": "sha256:abc"}
                       for i in rel.get("images", []) if "tag" in i],
            "files": [{"name": f["name"], "size": 1} for f in rel.get("files", [])]}})

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
