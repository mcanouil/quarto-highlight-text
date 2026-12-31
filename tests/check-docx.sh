#!/usr/bin/env bash
# Render coloured text to Word.
# Check that each run is valid, and keeps its text and formatting.
# Check that each block with a background or a border is in a table of one cell.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/

fail=0

# check <engine> <name>
check() {
	local engine="$1" name="$2" log
	rm -f "${name}.docx"
	if ! log="$("${engine}" render "${name}.qmd" </dev/null 2>&1)"; then
		echo "FAIL: ${name}.qmd failed to render with ${engine}." >&2
		printf '%s\n' "${log}" >&2
		fail=1
		return
	fi
	if ! python3 -I - "${name}.docx" <<'PYTHON'
import sys
import zipfile
import xml.etree.ElementTree as ET

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
ORDER = ["rStyle", "b", "bCs", "i", "iCs", "smallCaps", "strike", "color", "highlight", "u", "bdr", "shd", "vertAlign", "rtl"]
with zipfile.ZipFile(sys.argv[1]) as document:
    root = ET.fromstring(document.read("word/document.xml"))

errors = []
for text in root.iter(f"{W}t"):
    if len(text):
        errors.append("w:t holds elements: " + ", ".join(child.tag.split("}")[1] for child in text))
for run in root.iter(f"{W}r"):
    children = [child.tag for child in run]
    if f"{W}r" in children:
        errors.append("w:r inside w:r")
    if f"{W}rPr" in children:
        names = [child.tag.split("}")[1] for child in run.find(f"{W}rPr")]
        if children[0] != f"{W}rPr" or names != sorted(names, key=ORDER.index):
            errors.append(f"run properties out of order: {names}")

paragraphs = [p for p in root.iter(f"{W}p")]


def text_of(paragraph):
    return "".join(t.text or "" for t in paragraph.iter(f"{W}t"))


def properties(run):
    found = run.find(f"{W}rPr")
    if found is None:
        return {}
    return {child.tag.split("}")[1]: child.get(f"{W}fill", child.get(f"{W}val")) for child in found}


def paragraph_with(start):
    return next(p for p in paragraphs if text_of(p).lstrip().startswith(start))


def run_with(paragraph, text):
    return next(properties(r) for r in paragraph.iter(f"{W}r") if "".join(t.text or "" for t in r.findall(f"{W}t")) == text)


def expect(paragraph, text, **wanted):
    found = run_with(paragraph, text)
    for name, value in wanted.items():
        if name not in found or (value is not True and found[name] != value):
            errors.append(f"{text!r} has {found}, expected {name}={value}")


body = root.find(f"{W}body")
if body.find(f"{W}pPr") is not None:
    errors.append("w:pPr directly in w:body")
for parent in root.iter():
    tags = [child.tag for child in parent]
    if any(first == second == f"{W}tbl" for first, second in zip(tags, tags[1:])):
        errors.append("two tables next to each other")
for cell in root.iter(f"{W}tc"):
    if cell[-1].tag != f"{W}p":
        errors.append(f"a cell ends in {cell[-1].tag}")


def boxes_with(text):
    found = []
    for table in root.iter(f"{W}tbl"):
        cell = table.find(f"{W}tr/{W}tc")
        fill = cell.find(f"{W}tcPr/{W}shd")
        borders = table.find(f"{W}tblPr/{W}tblBorders")
        if (fill is not None or borders is not None) and text in "".join(t.text or "" for t in cell.iter(f"{W}t")):
            found.append(
                (
                    None if fill is None else fill.get(f"{W}fill"),
                    None if borders is None else [(b.tag.split("}")[1], b.get(f"{W}val"), b.get(f"{W}color")) for b in borders],
                )
            )
    return found


try:
    if sys.argv[1] == "docx-cell.docx":
        if boxes_with("boxed in a cell") != [("ffff00", None)]:
            errors.append(f"the cell holds the boxes {boxes_with('boxed in a cell')}")
    else:
        span, control = [p for p in paragraphs if text_of(p).lstrip().startswith("plain")]
        # The engine writes the control paragraph itself, so it gives the expected text.
        if text_of(span) != text_of(control) or "1 < 2 & &amp;" not in text_of(control):
            errors.append(f"the span shows {text_of(span)!r}, expected {text_of(control)!r}")
        box = {"color": "ff0000", "shd": "ffff00", "bdr": "dashed"}
        expect(span, "plain", **box)
        expect(span, "bold", b=True, **box)
        expect(span, "italic", i=True, **box)
        expect(span, "code", rStyle="VerbatimChar", **box)
        expect(span, "link", rStyle="Hyperlink", **box)
        expect(span, "2", vertAlign="subscript", **box)
        expect(span, "struck", strike=True, **box)
        if not any(properties(r) == box and r.find(f"{W}br") is not None for r in span.iter(f"{W}r")):
            errors.append("the line break is gone")
        if span.find(f"{W}hyperlink") is None:
            errors.append("the link is gone")
        if not any(e.tag.endswith("}oMath") for e in span):
            errors.append("the maths is gone")

        expect(paragraph_with("marked"), "marked", color="ff0000", highlight="yellow")

        nested = paragraph_with("outer")
        expect(nested, "outer", color="ff0000", shd="ffff00")
        expect(nested, "inner", color="00ff00", shd="ffff00")
        expect(nested, "linked", color="ff0000", shd="ffff00", rStyle="Hyperlink")
        expect(nested, "deep", color="00ff00", shd="ffff00", rStyle="Hyperlink")

        noted = paragraph_with("noted")
        expect(noted, "noted", color="ff0000")
        expect(noted, "end", color="ff0000")
        if noted.find(f".//{W}footnoteReference") is None:
            errors.append("the footnote is gone")
        pictures = [e for e in noted.iter() if e.tag.endswith("}docPr")]
        if [p.get("descr") for p in pictures] != ["a red dot"] and [p.get("title") for p in pictures] != ["a red dot"]:
            errors.append(f"the image lost its text: {[p.attrib for p in pictures]}")

        if run_with(paragraph_with("unstyled"), "unstyled"):
            errors.append("unstyled text has run properties")

        block = paragraph_with("block")
        if text_of(block) != "block bold link 1 < 2 & inner":
            errors.append(f"the block lost text: {text_of(block)!r}")
        expect(block, "block", color="0000ff")
        expect(block, "bold", b=True, color="0000ff")
        expect(block, "link", color="0000ff", rStyle="Hyperlink")
        expect(block, "inner", color="00ff00")

        def border(style, colour):
            return [(side, style, colour) for side in ("top", "left", "bottom", "right")]

        single = ("ffff00", border("single", "ff0000"))
        plain = ("ffff00", None)
        expected = {
            "boxed with a": [single],
            "listed item": [("ffff00", border("dashed", "ff0000"))],
            "tabled": [("ffff00", border("dashed", "ff0000"))],
            "around the nested": [plain],
            "nested box.": [plain, (None, border("double", "0000ff"))],
            "first of two": [plain],
            "second of two": [(None, border("dotted", "ff0000"))],
            "boxed in an item": [plain],
            "boxed after a table": [plain],
            "only coloured": [],
            "block bold": [],
        }
        for text, boxes in expected.items():
            if boxes_with(text) != boxes:
                errors.append(f"{text!r} is in the boxes {boxes_with(text)}, expected {boxes}")
        if paragraph_with("boxed with a").find(f"{W}hyperlink") is None:
            errors.append("the link in the box is gone")
        expect(paragraph_with("boxed with a"), "emphasis", i=True)
        expect(paragraph_with("only coloured"), "only", color="ff0000")
except (StopIteration, ValueError):
    errors.append("a paragraph or a run is missing")

if errors:
    sys.exit("\n".join(errors[:20]))
PYTHON
	then
		echo "FAIL: ${name}.docx from ${engine} is wrong." >&2
		fail=1
	fi
}

check quarto docx-runs
# Quarto 2 does not read grid tables, the only way to put a block in a cell.
check quarto docx-cell
if command -v q2 >/dev/null 2>&1; then
	check q2 docx-runs
else
	echo "SKIP: q2 is not on PATH, so the Quarto 2 checks did not run."
fi

if [ "${fail}" -eq 0 ]; then
	echo "OK: coloured Word text is in valid runs, and coloured blocks are in boxes."
fi
exit "${fail}"
