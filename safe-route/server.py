"""Local HTTP interface for the spatial model; bind to loopback by default."""
import hmac
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Lock
from model import RiskModel

model = RiskModel()
lock = Lock()


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, body):
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(body, allow_nan=False).encode())

    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"ok": True, "zones": 2500, "clusters": 4})
        else:
            self.reply(404, {"error": "Not found"})

    def do_POST(self):
        global model
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 2_000_000:
                raise ValueError("Invalid request size")
            body = json.loads(self.rfile.read(size))
            if self.path == "/rank":
                with lock:
                    result = model.rank(body["routes"], float(body.get("alpha", .35)))
                self.reply(200, result)
            elif self.path == "/refresh":
                token = os.getenv("MODEL_REFRESH_TOKEN", "")
                if not token or not hmac.compare_digest(self.headers.get("Authorization", ""), f"Bearer {token}"):
                    return self.reply(403, {"error": "Refresh not authorized"})
                fresh = RiskModel(body.get("reports", []))
                with lock:
                    model = fresh
                self.reply(200, {"ok": True, "zones": 2500})
            else:
                self.reply(404, {"error": "Not found"})
        except (KeyError, ValueError, TypeError, OverflowError):
            self.reply(400, {"error": "Invalid model request"})


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(os.getenv("MODEL_PORT", "5001"))), Handler).serve_forever()
