#!/usr/bin/env bash
# Render a page with a light and a dark theme but no brand dark colours.
# Check that each highlight has a dark copy, so it stays visible in dark mode.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/
quarto render . >/dev/null

fail=0
for tag in span div; do
  for mode in light dark; do
    if ! grep -q "<${tag} class=\"${mode}-content\"" _dark-fixture.html; then
      echo "FAIL: no ${mode} copy of the ${tag} highlight." >&2
      fail=1
    fi
  done
done
if [ "${fail}" -eq 0 ]; then
  echo "OK: every highlight has a light and a dark copy."
fi
exit "${fail}"
