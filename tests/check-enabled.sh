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

# Under Quarto 2 the brand warning appears once, and only for a document with a brand.
if command -v q2 >/dev/null 2>&1; then
	for fixture_expected in 'q2-no-brand.qmd:0' 'q2-inline-brand.qmd:1'; do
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
	rsync -a --delete ../_extensions/ q2-project-brand/_extensions/
	if ! log="$(cd q2-project-brand && q2 render --to html </dev/null 2>&1)"; then
		echo "FAIL: q2-project-brand failed to render under q2." >&2
		printf '%s\n' "${log}" >&2
		fail=1
	fi
	found="$(printf '%s\n' "${log}" | grep -c 'exposes no brand' || true)"
	if [ "${found}" != "1" ]; then
		echo "FAIL: q2-project-brand under q2 logged the brand warning ${found} time(s), expected 1." >&2
		fail=1
	fi
	if [ "${fail}" -eq 0 ]; then
		echo "OK: the brand warning under q2 is logged once for a branded document only."
	fi
else
	echo "SKIP: q2 is not on PATH, so the Quarto 2 brand check did not run."
fi
exit "${fail}"
