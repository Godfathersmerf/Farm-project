"""Stand-in for the GitHub release list and Hugging Face, so the built-in AI download
can be tested offline. Serves every file in FOLDER under /files/, and
/releases/latest lists the .zip/.tar.gz files there as release assets.
Run: python3 tests/fake_release_server.py 18090 FOLDER"""
import json, os, sys
from http.server import SimpleHTTPRequestHandler, HTTPServer

PORT = int(sys.argv[1])
FOLDER = os.path.abspath(sys.argv[2])


class H(SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=FOLDER, **kw)

    def do_GET(self):
        if self.path.startswith("/releases/"):
            assets = [{"name": n, "browser_download_url": "http://127.0.0.1:%d/files/%s" % (PORT, n)}
                      for n in sorted(os.listdir(FOLDER)) if n.endswith((".zip", ".tar.gz"))]
            b = json.dumps({"tag_name": "test", "assets": assets}).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)
            return
        if self.path.startswith("/files/"):
            self.path = self.path[len("/files"):]
        return super().do_GET()


HTTPServer(("127.0.0.1", PORT), H).serve_forever()
