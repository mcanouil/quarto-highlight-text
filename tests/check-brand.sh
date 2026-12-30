#!/usr/bin/env bash
# Check that brand palette names and roles give their light and dark colours.
# Quarto 2 before 2.0.56 has no brand API, so only the hex colour applies there.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/

fail=0

# check <engine> <marker>...
check() {
	local engine="$1" log marker
	shift
	rm -f brand-colours.html
	if ! log="$("${engine}" render brand-colours.qmd --to html </dev/null 2>&1)"; then
		echo "FAIL: brand-colours.qmd failed to render with ${engine}." >&2
		printf '%s\n' "${log}" >&2
		fail=1
		return
	fi
	for marker in "$@"; do
		if ! grep -q -- "${marker}" brand-colours.html; then
			echo "FAIL: brand-colours.html from ${engine} has no '${marker}'." >&2
			fail=1
		fi
	done
}

brand_markers=()
for mode_colour in 'light:00ff00' 'dark:00ff00' 'light:008080' 'dark:00ffff' 'light:123456' 'dark:abcdef'; do
	brand_markers+=("class=\"${mode_colour%%:*}-content\" style=\"color: #${mode_colour##*:};\"")
done

check quarto "${brand_markers[@]}"

if command -v q2 >/dev/null 2>&1; then
	q2_version="$(q2 --version | awk '{print $NF}')"
	if [ "$(printf '%s\n' '2.0.56' "${q2_version}" | sort -V | head -n 1)" = '2.0.56' ]; then
		check q2 "${brand_markers[@]}"
	else
		check q2 'color: #00ff00'
	fi
else
	echo "SKIP: q2 is not on PATH, so the Quarto 2 checks did not run."
fi

if [ "${fail}" -eq 0 ]; then
	echo "OK: brand colours apply."
fi
exit "${fail}"
