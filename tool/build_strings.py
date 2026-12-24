"""Writes lib/l10n/*.arb from tool/strings.txt (key|English|Tamil|Telugu|Hindi),
and the Android texts of the home-screen widget.

Run it after editing strings.txt, then `flutter gen-l10n`.
"""

import json
import re
from pathlib import Path
from xml.sax.saxutils import escape

root = Path(__file__).resolve().parent.parent
rows = [line.split("|") for line in (root / "tool/strings.txt").read_text("utf-8").splitlines() if line]
seen = set()
for row in rows:
    assert len(row) == 5 and all(row), f"needs a key and four texts: {row}"
    assert row[0] not in seen, f"duplicate key: {row[0]}"
    seen.add(row[0])
    names = [sorted(re.findall(r"\{(\w+)\}", text)) for text in row[1:]]
    assert all(n == names[0] for n in names), f"placeholders differ: {row[0]}"

for column, language in enumerate(("en", "ta", "te", "hi"), start=1):
    out = {"@@locale": language}
    for row in rows:
        out[row[0]] = row[column]
        placeholders = dict.fromkeys(re.findall(r"\{(\w+)\}", row[1]))
        if placeholders:
            out["@" + row[0]] = {
                "placeholders": {p: {"type": "int" if p == "n" else "String"} for p in placeholders}
            }
    path = root / f"lib/l10n/app_{language}.arb"
    path.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", "utf-8")

    # Android shows these itself, before the app has ever run.
    texts = {"widget_name": "widgetName", "widget_description": "widgetDescription", "widget_empty": "widgetEmpty"}
    folder = "values" if language == "en" else f"values-{language}"
    xml = root / f"android/app/src/main/res/{folder}/strings.xml"
    xml.parent.mkdir(exist_ok=True)
    lines = [f'    <string name="{name}">{escape(out[key])}</string>' for name, key in texts.items()]
    xml.write_text("\n".join([
        '<?xml version="1.0" encoding="utf-8"?>',
        "<!-- Written by tool/build_strings.py. -->",
        "<resources>",
        *lines,
        "</resources>",
        "",
    ]), "utf-8")

print(len(rows), "strings")
