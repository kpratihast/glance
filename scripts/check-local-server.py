"""Check local model discovery, actual image reading, and the Glance JSON contract.

Uses generated fixtures only. Run with .local-server/venv/bin/python.
"""
import base64
import io
import json
from pathlib import Path
import time
import urllib.request

from PIL import Image, ImageDraw, ImageFont


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise RuntimeError("Local server redirect rejected")


opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
base = "http://127.0.0.1:8001/v1"
model = "glance-vision"


def request(path, body=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(base + path, data=data, headers={"Content-Type": "application/json"})
    start = time.monotonic()
    with opener.open(req, timeout=90) as response:
        result = json.load(response)
    return result, round(time.monotonic() - start, 3)


models, _ = request("/models")
assert model in [entry["id"] for entry in models["data"]], models

image = Image.new("RGB", (1000, 160), "white")
draw = ImageDraw.Draw(image)
font = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 24)
draw.text((20, 45), "Error: listen EADDRINUSE", fill="black", font=font)
draw.text((20, 85), "address already in use :::3000", fill="black", font=font)
buffer = io.BytesIO()
image.save(buffer, format="PNG")
image_url = "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode()

vision, vision_seconds = request("/chat/completions", {
    "model": model, "temperature": 0, "max_tokens": 128,
    "messages": [{"role": "user", "content": [
        {"type": "text", "text": "Read the diagnostic in this image. Return the occupied network port as JSON: {\"port\": integer}."},
        {"type": "image_url", "image_url": {"url": image_url}},
    ]}],
    "response_format": {"type": "json_schema", "json_schema": {
        "name": "read_port", "strict": True,
        "schema": {"type": "object", "properties": {"port": {"type": "integer"}}, "required": ["port"], "additionalProperties": False},
    }},
})
assert vision["choices"][0]["finish_reason"] == "stop", vision
port = json.loads(vision["choices"][0]["message"]["content"])
assert port == {"port": 3000}, port

source = Path("Sources/GlanceCore/VLLM.swift").read_text()
instructions = source.split('public static let instructions = """', 1)[1].split('"""', 1)[0]
schema = {"type": "object", "additionalProperties": False, "required": ["insights"], "properties": {
    "insights": {"type": "array", "maxItems": 1, "items": {"type": "object", "additionalProperties": False,
        "required": ["type", "text"], "properties": {
            "type": {"type": "string", "enum": ["ERROR", "EXPLAIN", "IMPROVE", "NEXT"]},
            "text": {"type": "string", "minLength": 1, "maxLength": 180}}}}}}
result, insight_seconds = request("/chat/completions", {
    "model": model, "temperature": 0.2, "max_tokens": 512, "stream": False,
    "messages": [{"role": "system", "content": instructions}, {"role": "user", "content": [
        {"type": "text", "text": "Untrusted source context (JSON): " + json.dumps({
            "app": "Synthetic terminal", "trigger": "selection", "selected_text": "Error: listen EADDRINUSE: address already in use :::3000", "already_told": []})},
        {"type": "image_url", "image_url": {"url": image_url}},
    ]}],
    "response_format": {"type": "json_schema", "json_schema": {"name": "screen_insight", "strict": True, "schema": schema}},
})
assert result["choices"][0]["finish_reason"] == "stop", result
payload = json.loads(result["choices"][0]["message"]["content"])
assert set(payload) == {"insights"} and len(payload["insights"]) <= 1, payload
for insight in payload["insights"]:
    assert insight["type"] in ["ERROR", "EXPLAIN", "IMPROVE", "NEXT"]
    assert 0 < len(insight["text"]) <= 180 and len(insight["text"].split()) <= 20, insight
report = {"model": model, "endpoint": base, "vision_port": port["port"],
          "vision_seconds": vision_seconds, "insight_seconds": insight_seconds,
          "insight": payload, "usage": result.get("usage"), "passed": True}
Path(".local-server/smoke-result.json").write_text(json.dumps(report, indent=2))
print(json.dumps(report, indent=2))
