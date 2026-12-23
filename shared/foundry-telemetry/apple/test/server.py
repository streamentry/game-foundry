"""Local stand-in for the statistics service. Usage: server.py <folder>. Prints its port."""
import http.server, json, sys, time
from pathlib import Path

out = Path(sys.argv[1])
replies = {"ok": (202, {}, {"accepted": 1, "rejected": 0}), "busy": (429, {"retry-after": "120"}, {}), "bad": (400, {}, {}),
           "moved": (302, {"location": "/elsewhere"}, {}), "big": (202, {}, {"x": "y" * 200000})}

class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("content-length", 0)))
        n = len(list(out.glob("*.json")))
        (out / f"{n:03d}.json").write_text(json.dumps({"path": self.path, "headers": {k.lower(): v for k, v in self.headers.items()}, "body": body.decode()}))
        kind = self.path.split("/")[1]
        if kind == "slow":
            time.sleep(4)
        code, headers, reply = replies.get(kind, replies["ok"])
        data = json.dumps(reply).encode()
        try:
            self.send_response(code)
            for k, v in headers.items():
                self.send_header(k, v)
            self.send_header("content-length", str(len(data)))
            self.send_header("set-cookie", "track=1")
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass
    do_GET = do_POST
    def log_message(self, *a): pass

s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
print(s.server_address[1], flush=True)
s.serve_forever()
