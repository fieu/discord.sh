"""Stand-in for Discord's webhook API. Usage: mock_discord.py <directory>

Writes its port to <directory>/port and the last request to <directory>/{method,path,payload,file,filename}.
"""
import email
import http.server
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1])
PNG = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89"


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code, body=b""):
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        found = {"/avatar.png": PNG, "/page.html": b"<html></html>"}.get(self.path)
        self.reply(200 if found else 404, found or b"")

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        kind = self.headers["Content-Type"]
        if kind.startswith("multipart/form-data"):
            form = email.message_from_bytes(b"Content-Type: " + kind.encode() + b"\r\n\r\n" + body)
            for part in form.get_payload():
                data = part.get_payload(decode=True)
                if part.get_param("name", header="content-disposition") == "file":
                    (out / "file").write_bytes(data)
                    (out / "filename").write_text(part.get_filename())
                else:
                    body = data
        (out / "method").write_text(self.command)
        (out / "path").write_text(self.path)
        (out / "payload").write_bytes(body)
        if self.path.startswith("/redirect"):
            self.send_response(307)
            self.send_header("Location", "/api/webhooks/1/token")
            self.send_header("Content-Length", "0")
            return self.end_headers()
        if self.path.startswith("/invalid"):
            return self.reply(401, b'{"message": "Invalid Webhook Token", "code": 50027}')
        try:
            json.loads(body)
        except ValueError:
            return self.reply(400, b'{"message": "The request body contains invalid JSON.", "code": 50109}')
        if "wait=true" in self.path:
            return self.reply(200, b'{"id": "1"}')
        self.reply(204)

    do_PATCH = do_POST


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
(out / "port.tmp").write_text(str(server.server_port))
(out / "port.tmp").rename(out / "port")
server.serve_forever()
