"""Sources/data.json מתוך data.js של אפליקציית האנדרואיד. שימוש: python -I -X utf8 tools/data.py"""
import json
from pathlib import Path
src = (Path.home() / "kelim-android/arvit-gen/data.js").read_text(encoding="utf-8")
data, _ = json.JSONDecoder().raw_decode(src[src.index("=") + 1:])
out = [{"id": c["id"], "name": c["n"], "items": [
    {"ar": p[0], "nikud": p[1], "he": p[2], "translit": p[3], "audio": p[4], "latin": p[5], "keys": p[6] if len(p) > 6 else ""}
    for p in c["i"]]} for c in data]
root = Path(__file__).resolve().parent.parent
(root / "Sources/data.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
assert all((root / "audio" / f"{i['audio']}.mp3").exists() for c in out for i in c["items"])
print(len(out), sum(len(c["items"]) for c in out))
