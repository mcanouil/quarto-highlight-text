#!/usr/bin/env bash
# Render a page several times, with two themes and with one theme.
# Check that the light copy comes first and that the attributes keep their source order.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/

awk '!/^ +(theme|light|dark):/ && !/^  html:$/ { sub(/^format:$/, "format: html"); print }' \
  _order-fixture.qmd >_order-one-theme.qmd
trap 'rm -f _order-one-theme.qmd _order-one-theme.html' EXIT

for page in _order-fixture _order-one-theme; do
  first=''
  for run in 1 2 3 4 5 6 7 8; do
    quarto render "${page}.qmd" >/dev/null 2>&1
    body="$(sed -n '/<main/,/<\/main>/p' "${page}.html")"
    if [ -z "${first}" ]; then
      first="${body}"
    elif [ "${body}" != "${first}" ]; then
      echo "FAIL: ${page}: render ${run} differs from render 1." >&2
      diff <(printf '%s\n' "${first}") <(printf '%s\n' "${body}") >&2 || true
      exit 1
    fi
  done

  if ! grep -q 'data-alpha="1" data-beta="2" data-gamma="3"' <<<"${first}"; then
    echo "FAIL: ${page}: the attributes are not in their source order." >&2
    exit 1
  fi
  if [ "${page}" = _order-fixture ] && ! grep -q 'class="light-content".*class="dark-content"' <<<"${first}"; then
    echo "FAIL: ${page}: the light copy does not come before the dark copy." >&2
    exit 1
  fi
done
echo "OK: every render gives the same page."
