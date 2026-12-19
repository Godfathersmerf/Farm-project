"""Tiny stand-in for llama-server, for checking the HTTP wiring without a model.
Run: python3 tests/fake_llm_server.py 18080"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer


class H(BaseHTTPRequestHandler):
    def _send(self, obj):
        b = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        self._send({"data": [{"id": "fake"}]})

    def do_POST(self):
        req = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        assert req["response_format"]["type"] == "json_schema"
        schema = req["response_format"]["json_schema"]["schema"]
        if "beat_id" in schema["properties"]:  # story director: pick the first eligible beat
            beat = schema["properties"]["beat_id"]["enum"][0]
            content = json.dumps({"beat_id": beat, "text": "Fake director text for " + beat + ".", "reason": "first one"})
            self._send({"choices": [{"message": {"role": "assistant", "content": content}}]})
            return
        line = "I remember! (system prompt had %d chars)" % len(req["messages"][0]["content"])
        content = json.dumps({"line": line, "mood": "happy", "remember": ""})
        self._send({"choices": [{"message": {"role": "assistant", "content": content}}]})


HTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 18080), H).serve_forever()
