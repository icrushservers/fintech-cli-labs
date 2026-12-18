"""rates-api: a tiny FX reference-rate service for Lecture 11 (Python standard library only).

GET /health                  -> {"status": "ok"}
GET /rates?date=YYYY-MM-DD   -> {"amount": 1.0, "base": "USD", "date": ..., "rates": {...}}   (404 if unknown)

Rates are units of currency per 1 USD, in the same shape as the Frankfurter API's v1 responses.
Listens on 0.0.0.0:$PORT (default 8080). Inside a container, 127.0.0.1 would be unreachable from outside.
"""
import json
import os
import signal
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
RATES = json.load(open(os.path.join(HERE, "rates.json")))


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/health":
            return self._send(200, {"status": "ok"})
        if url.path == "/rates":
            day = parse_qs(url.query).get("date", [""])[0]
            if day in RATES:
                return self._send(200, {"amount": 1.0, "base": "USD", "date": day, "rates": RATES[day]})
            return self._send(404, {"error": f"no rates for date '{day}'"})
        return self._send(404, {"error": "not found"})

    def log_message(self, fmt, *args):      # one line per request on stdout -> `docker logs`
        sys.stdout.write("%s %s\n" % (self.address_string(), fmt % args))
        sys.stdout.flush()


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8080"))
    # As PID 1 in a container, a signal with no handler is ignored, so `docker stop` and Kubernetes would wait
    # out their grace period (10 s / 30 s) and then kill us. Exit cleanly on SIGTERM instead.
    signal.signal(signal.SIGTERM, lambda signum, frame: sys.exit(0))
    print(f"rates-api listening on 0.0.0.0:{port} with {len(RATES)} dates", flush=True)
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()
