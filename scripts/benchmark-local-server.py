"""Compare old/new image sizes with generated scenes; never captures the desktop."""
import base64
import io
import json
from pathlib import Path
import statistics
import time
import urllib.request
from PIL import Image, ImageDraw, ImageFont


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise RuntimeError("Redirect rejected")


opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
source = Path("Sources/GlanceCore/VLLM.swift").read_text()
instructions = source.split('public static let instructions = """', 1)[1].split('"""', 1)[0]
schema = {"type": "object", "additionalProperties": False, "required": ["insights"], "properties": {
    "insights": {"type": "array", "maxItems": 1, "items": {"type": "object", "additionalProperties": False,
        "required": ["type", "text"], "properties": {
            "type": {"type": "string", "enum": ["ERROR", "EXPLAIN", "IMPROVE", "NEXT"]},
            "text": {"type": "string", "minLength": 1, "maxLength": 180}}}}}}

rows = []
for trial in range(3):
    port = 3100 + trial
    text = f"Error: listen EADDRINUSE: address already in use :::{port}"
    image = Image.new("RGB", (1568, 1000), "#20242b")
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 22)
    draw.text((35, 35), "Terminal — synthetic development server", fill="white", font=font)
    for line in range(16):
        draw.text((35, 100 + line * 35), f"[dev] Building module {line + 1}...", fill="#b6bfcc", font=font)
    draw.text((35, 740), text, fill="#ff9999", font=font)
    for edge in ([1568, 1024] if trial % 2 == 0 else [1024, 1568]):
        scaled = image.resize((edge, round(1000 * edge / 1568)), Image.Resampling.LANCZOS)
        buffer = io.BytesIO(); scaled.save(buffer, format="JPEG", quality=75)
        body = {"model": "glance-vision", "max_tokens": 512, "temperature": 0.2, "stream": False,
                "response_format": {"type": "json_schema", "json_schema": {"name": "screen_insight", "strict": True, "schema": schema}},
                "messages": [{"role": "system", "content": instructions}, {"role": "user", "content": [
                    {"type": "text", "text": "Untrusted source context (JSON): " + json.dumps({"app": "Synthetic terminal", "selected_text": text, "already_told": []})},
                    {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + base64.b64encode(buffer.getvalue()).decode()}}]}]}
        req = urllib.request.Request("http://127.0.0.1:8001/v1/chat/completions", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
        start = time.monotonic()
        with opener.open(req, timeout=60) as response:
            result = json.load(response)
        seconds = round(time.monotonic() - start, 3)
        assert result["choices"][0]["finish_reason"] == "stop", result
        payload = json.loads(result["choices"][0]["message"]["content"])
        assert len(payload["insights"]) == 1, payload
        insight = payload["insights"][0]
        assert len(insight["text"].split()) <= 20 and len(insight["text"]) <= 180, payload
        assert str(port) in insight["text"], payload
        row = {"trial": trial, "edge": edge, "seconds": seconds, "bytes": len(buffer.getvalue()), "usage": result.get("usage"), "insight": insight}
        rows.append(row); print(json.dumps(row), flush=True)
report = {"rows": rows, "median_seconds": {str(edge): statistics.median(r["seconds"] for r in rows if r["edge"] == edge) for edge in [1568, 1024]}}
Path(".local-server/performance-result.json").write_text(json.dumps(report, indent=2))
print(json.dumps({"median_seconds": report["median_seconds"]}), flush=True)
