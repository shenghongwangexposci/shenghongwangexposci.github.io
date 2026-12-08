#!/bin/bash
# Build the public CV from the CV project and publish it to the website.
#
#   scripts/sync-cv.sh           build + copy into assets/ (local only)
#   scripts/sync-cv.sh --push    also commit and push, so the live site updates
#
# Source of truth: ~/Documents/CV/"Full CV.tex" + publications.bib
# (override the folder with CV_DIR=/path/to/cv). The public copy never
# contains the phone number: it is stripped from the header before building,
# and the build fails if anything phone-shaped is still in the result.
set -euo pipefail

export PATH="/Library/TeX/texbin:/opt/homebrew/bin:/usr/local/bin:$PATH"

CV_DIR="${CV_DIR:-$HOME/Documents/CV}"
SITE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$SITE_DIR/assets/Shenghong-Wang-CV.pdf"
PUSH=0
[ "${1:-}" = "--push" ] && PUSH=1

[ -f "$CV_DIR/Full CV.tex" ] || { echo "Missing $CV_DIR/Full CV.tex" >&2; exit 1; }
[ -f "$CV_DIR/publications.bib" ] || { echo "Missing $CV_DIR/publications.bib" >&2; exit 1; }

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

cp "$CV_DIR/Full CV.tex" "$BUILD/cv.tex"
cp "$CV_DIR/publications.bib" "$BUILD/"

# Public version: drop "Mobile: <number> $|$" from the header.
perl -0pi -e 's/Mobile:\s*[0-9()+.\- ]+\s*\$\|\$\s*//' "$BUILD/cv.tex"
if grep -Eq '[0-9]{3}[-. ][0-9]{3}[-. ][0-9]{4}|Mobile:' "$BUILD/cv.tex"; then
  echo "Refusing to build: a phone number or 'Mobile:' is still in the source." >&2
  exit 1
fi

(cd "$BUILD" && latexmk -pdf -interaction=nonstopmode -halt-on-error cv.tex >build.log 2>&1) || {
  echo "LaTeX build failed; last lines of the log:" >&2
  tail -25 "$BUILD/build.log" >&2
  exit 1
}

pdftotext -layout "$BUILD/cv.pdf" "$BUILD/new.txt"
grep -q "shenghongwang.expo.sci@gmail.com" "$BUILD/new.txt" || { echo "Built PDF looks empty or malformed." >&2; exit 1; }
if grep -Eq '[0-9]{3}[-. ][0-9]{3}[-. ][0-9]{4}' "$BUILD/new.txt"; then
  echo "Refusing to publish: phone-like number found in the built PDF." >&2
  exit 1
fi

if [ -f "$OUT" ]; then
  pdftotext -layout "$OUT" "$BUILD/old.txt"
  if cmp -s "$BUILD/old.txt" "$BUILD/new.txt"; then
    echo "Website CV already matches the CV project. Nothing to do."
    exit 0
  fi
fi

cp "$BUILD/cv.pdf" "$OUT"
echo "Updated $OUT"

if [ "$PUSH" = 1 ]; then
  cd "$SITE_DIR"
  git pull --ff-only
  git add assets/Shenghong-Wang-CV.pdf
  git commit -m "Update CV from CV project" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
  git push
  echo "Pushed. The live site updates in about a minute."
fi
