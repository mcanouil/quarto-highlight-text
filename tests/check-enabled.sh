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
exit "${fail}"
