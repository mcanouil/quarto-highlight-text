#!/usr/bin/env bash
# Render coloured text with XML characters to PowerPoint.
# Check that each slide is XML, and that the coloured text reads like the plain text.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/

fail=0

# check <engine>
check() {
	local engine="$1" log
	rm -f pptx-escape.pptx
	if ! log="$("${engine}" render pptx-escape.qmd </dev/null 2>&1)"; then
		echo "FAIL: pptx-escape.qmd failed to render with ${engine}." >&2
		printf '%s\n' "${log}" >&2
		fail=1
		return
	fi
	if ! python3 -I - pptx-escape.pptx <<'PYTHON'
import sys
import zipfile
import xml.etree.ElementTree as ET

A = "{http://schemas.openxmlformats.org/drawingml/2006/main}"
paragraphs = {}
with zipfile.ZipFile(sys.argv[1]) as deck:
    for name in deck.namelist():
        if name.startswith("ppt/slides/") and name.endswith(".xml"):
            try:
                slide = ET.fromstring(deck.read(name))
            except ET.ParseError as error:
                sys.exit(f"{name} is not XML: {error}")
            texts = ["".join(t.text or "" for t in p.iter(f"{A}t")) for p in slide.iter(f"{A}p")]
            paragraphs[texts[0]] = texts[1:]

# The engine writes the control paragraph itself, so it gives the expected text.
expected = paragraphs["Control"]
if not all(part in "".join(expected) for part in ("1 < 2 > 0 &", "&amp;", "caf\u00e9")):
    sys.exit(f"the control paragraph lost its text: {expected!r}")
for title in ("Inline", "Block"):
    if paragraphs[title] != expected:
        sys.exit(f"{title} shows {paragraphs[title]!r}, expected {expected!r}")
PYTHON
	then
		echo "FAIL: the deck from ${engine} is wrong." >&2
		fail=1
	fi
}

check quarto
if command -v q2 >/dev/null 2>&1; then
	check q2
else
	echo "SKIP: q2 is not on PATH, so the Quarto 2 checks did not run."
fi

if [ "${fail}" -eq 0 ]; then
	echo "OK: coloured PowerPoint text is escaped."
fi
exit "${fail}"
