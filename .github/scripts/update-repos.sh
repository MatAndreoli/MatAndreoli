#!/usr/bin/env bash
# Rewrites the "Recently updated" list in README.md.
# Lists public, non-fork repos that have a description. Needs gh and jq.
set -euo pipefail

user=MatAndreoli
limit=5
# Featured by hand in the README, or left out on purpose.
exclude='["MatAndreoli", "homelabless", "StockMarketScrapyAzFunc", "StockMarketWhatsAppBot", "ocr-project", "homelabless-deprecated"]'

cd "$(dirname "$0")/../.."

for marker in start end; do
  if [ "$(grep -cxF "<!-- repos:$marker -->" README.md)" != 1 ]; then
    echo "README.md must have exactly one repos:$marker marker" >&2
    exit 1
  fi
done

list=$(mktemp)
out=$(mktemp)
trap 'rm -f "$list" "$out"' EXIT

gh api --paginate "users/$user/repos?type=owner&per_page=100" |
  jq -rs --argjson exclude "$exclude" --argjson limit "$limit" '
    add
    | map(select(
        (.private or .fork or .archived | not)
        and (.description // "" | test("\\S"))
        and (.name | IN($exclude[]) | not)))
    | sort_by(.pushed_at) | reverse | .[:$limit][]
    | "- **[\(.name)](\(.html_url))**: \(.description | gsub("\\s+"; " "))"
  ' > "$list"

if [ ! -s "$list" ]; then
  echo "No repos found, leaving README.md as it is" >&2
  exit 1
fi

awk -v list="$list" '
  $0 == "<!-- repos:end -->" { skip = 0 }
  !skip { print }
  $0 == "<!-- repos:start -->" {
    while ((getline line < list) > 0) print line
    skip = 1
  }
' README.md > "$out"
cat "$out" > README.md
