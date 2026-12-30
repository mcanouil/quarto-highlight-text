#!/usr/bin/env bash
# Render the fixtures and check that `enabled: false` leaves the page unchanged.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/
quarto render . >/dev/null

fail=0
for marker in 'color: red' 'background-color: yellow' 'color: blue' 'background-color: #eeeeee'; do
	if ! grep -q -- "${marker}" _enabled-fixture.html; then
		echo "FAIL: the enabled page has no '${marker}'." >&2
		fail=1
	fi
	if grep -q -- "${marker}" _disabled-fixture.html; then
		echo "FAIL: the disabled page still has '${marker}'." >&2
		fail=1
	fi
done
if ! grep -q 'Block marker' _disabled-fixture.html; then
	echo "FAIL: the disabled page lost its text." >&2
	fail=1
fi
if [ "${fail}" -eq 0 ]; then
	echo "OK: the enabled switch works."
fi

# Under Quarto 2 without a brand API, the brand warning appears once, and only for a document with a brand.
if command -v q2 >/dev/null 2>&1; then
	# Quarto 2 has the brand and PDF engine APIs from 2.0.56.
	q2_version="$(q2 --version | awk '{print $NF}')"
	q2_has_api=false
	inline_brand_warnings=1
	if [ "$(printf '%s\n' '2.0.56' "${q2_version}" | sort -V | head -n 1)" = '2.0.56' ]; then
		q2_has_api=true
		inline_brand_warnings=0
	fi

	for fixture_expected in 'q2-no-brand.qmd:0' "q2-inline-brand.qmd:${inline_brand_warnings}"; do
		fixture="${fixture_expected%%:*}"
		expected="${fixture_expected##*:}"
		if ! log="$(q2 render "${fixture}" --to html </dev/null 2>&1)"; then
			echo "FAIL: ${fixture} failed to render under q2." >&2
			printf '%s\n' "${log}" >&2
			fail=1
			continue
		fi
		if ! grep -q -- 'color: red' "${fixture%.qmd}.html"; then
			echo "FAIL: ${fixture} under q2 has no 'color: red'." >&2
			fail=1
		fi
		found="$(printf '%s\n' "${log}" | grep -c 'exposes no brand' || true)"
		if [ "${found}" != "${expected}" ]; then
			echo "FAIL: ${fixture} under q2 logged the brand warning ${found} time(s), expected ${expected}." >&2
			fail=1
		fi
	done
	# A `brand` key without light and dark gives its colour when q2 has the brand API.
	if "${q2_has_api}" && ! grep -q -- 'color: #123456' q2-inline-brand.html; then
		echo "FAIL: q2-inline-brand.qmd under q2 has no brand colour." >&2
		fail=1
	fi
	# q2 ignores a `_brand.yml` that no `brand` key names, so it logs no brand warning.
	rsync -a --delete ../_extensions/ q2-project-brand/_extensions/
	if ! log="$(cd q2-project-brand && q2 render --to html </dev/null 2>&1)"; then
		echo "FAIL: q2-project-brand failed to render under q2." >&2
		printf '%s\n' "${log}" >&2
		fail=1
	fi
	found="$(printf '%s\n' "${log}" | grep -c 'exposes no brand' || true)"
	if [ "${found}" != "0" ]; then
		echo "FAIL: q2-project-brand under q2 logged the brand warning ${found} time(s), expected 0." >&2
		fail=1
	fi
	if [ "${fail}" -eq 0 ]; then
		echo "OK: the brand warning under q2 is logged only for a brand that cannot be read."
	fi

	# q2 builds a PDF with LuaLaTeX unless the document sets another engine.
	# Without the PDF engine API, LaTeX output keeps the text unstyled and says so.
	latex_fixtures=('q2-no-brand:\highLight' 'q2-pdflatex:\colorbox')
	if ! "${q2_has_api}"; then
		latex_fixtures=('q2-no-brand:yellow background' 'q2-pdflatex:yellow background')
	fi
	for fixture_expected in "${latex_fixtures[@]}"; do
		fixture="${fixture_expected%%:*}"
		expected="${fixture_expected##*:}"
		if ! log="$(q2 render "${fixture}.qmd" --to latex </dev/null 2>&1)"; then
			echo "FAIL: ${fixture}.qmd failed to render to LaTeX under q2." >&2
			printf '%s\n' "${log}" >&2
			fail=1
			continue
		fi
		if ! "${q2_has_api}" && ! grep -q 'LaTeX highlighting is not applied' <<<"${log}"; then
			echo "FAIL: ${fixture}.qmd under q2 does not say that LaTeX highlighting is off." >&2
			fail=1
		fi
		if ! grep -qF -- "${expected}" "${fixture}.tex"; then
			printf "FAIL: %s.tex under q2 has no '%s'.\n" "${fixture}" "${expected}" >&2
			fail=1
		fi
	done
	if "${q2_has_api}" && ! grep -qF -- '\usepackage{luacolor, lua-ul}' q2-no-brand.tex; then
		echo "FAIL: q2-no-brand.tex under q2 does not load lua-ul." >&2
		fail=1
	fi
	if [ "${fail}" -eq 0 ]; then
		echo "OK: LaTeX under q2 ${q2_version} gives the expected output."
	fi
else
	echo "SKIP: q2 is not on PATH, so the Quarto 2 checks did not run."
fi
exit "${fail}"
