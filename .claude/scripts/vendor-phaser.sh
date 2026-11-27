#!/usr/bin/env bash
# vendor-phaser.sh — put Phaser into a one-shot's vendor/ folder so a 2D game plays from a
# double-clicked index.html, offline, and record where it came from.
#
# Phaser ships a plain-script build (dist/phaser.min.js, a global Phaser), so nothing is
# bundled: the pinned file is downloaded with curl, or taken from the npm package when curl
# is missing or fails, and checked against a pinned SHA-256 before it is kept. A file that
# does not match is never written. It fetches once; the game never does.
#
# Usage: bash .claude/scripts/vendor-phaser.sh <game-folder> [--dry-run] [--root DIR]
#   <game-folder>  the one-shot's folder, for example prototypes/beacon-storm
#   --dry-run      say which way it would fetch; fetch nothing
#   --root DIR     the project; defaults to the repo this script is in
#   -h, --help     this text
#
# Output: TSV.
#   fetch     curl | npm | kept    how the file arrives; kept: the pinned file is there already
#   file      <path> <bytes>       vendor/phaser.min.js
#   origin    <added|kept>         the vendor/phaser.min.js entry in assets/provenance.yaml
#   not_done  <why>                exit 3 or 4; nothing was written
#
# Exit codes: 0 done; 1 the folder is missing or a write failed; 2 usage error; 3 neither curl
# nor Node.js is installed, or nothing here computes a SHA-256; 4 the fetch failed (offline) or
# the file fetched is not the pinned one.
#
# bash 3.2 and BWK awk safe, no Python.

set -u
LC_ALL=C
export LC_ALL

# Pinned so every game gets the same library: the web Phaser starter's version
# (.claude/engines/web/starters/phaser/package.json), so a one-shot that grows keeps it. Moving
# it is a deliberate change, tested like any other: the version, the size and the hash together.
PHASER_VERSION=4.2.1
PHASER_BYTES=1375976
PHASER_SHA256=66348b1b5141e49b7d5ebbe688cddcb502eab1cb00f21c538686a5b2c5abe4de

HERE="$(cd "$(dirname "$0")" && pwd)"
GAME=""; DRY=0; ROOT_ARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --root) [ $# -ge 2 ] || { echo "vendor-phaser: --root needs a value" >&2; exit 2; }; ROOT_ARG="$2"; shift 2 ;;
    -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -?*) echo "vendor-phaser: unknown argument: $1 (try --help)" >&2; exit 2 ;;
    *) [ -z "$GAME" ] || { echo "vendor-phaser: one game folder only" >&2; exit 2; }; GAME="$1"; shift ;;
  esac
done
[ -n "$GAME" ] || { echo "vendor-phaser: a game folder is needed (try --help)" >&2; exit 2; }
ROOT="$(cd "${ROOT_ARG:-$HERE/../..}" 2>/dev/null && pwd)" || { echo "vendor-phaser: no such folder: $ROOT_ARG" >&2; exit 1; }
GAME="${GAME%/}"
DEST="$ROOT/$GAME"
[ -d "$DEST" ] || { echo "vendor-phaser: no such game folder: $GAME" >&2; exit 1; }

size() { wc -c < "$1" | tr -d ' '; }
sha() { # sha <file> -- its SHA-256 in lower-case hex, or nothing when no tool is here
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{ print $1 }'
  elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{ print $1 }'
  elif command -v openssl >/dev/null 2>&1; then openssl dgst -sha256 "$1" | awk '{ print $NF }'
  fi
}
pinned() { [ -f "$1" ] && [ "$(size "$1")" = "$PHASER_BYTES" ] && [ "$(sha "$1")" = "$PHASER_SHA256" ]; }

OUT="$DEST/vendor/phaser.min.js"
HAVE_CURL=0; command -v curl >/dev/null 2>&1 && HAVE_CURL=1
HAVE_NPM=0; command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1 && HAVE_NPM=1
if pinned "$OUT"; then MODE=kept
elif [ "$HAVE_CURL" = 1 ]; then MODE=curl
elif [ "$HAVE_NPM" = 1 ]; then MODE=npm
else printf 'not_done\tneither curl nor Node.js is installed; install Node.js from nodejs.org\n'; exit 3
fi
printf 'fetch\t%s\n' "$MODE"
[ "$DRY" = 1 ] && exit 0

if [ "$MODE" != kept ]; then
  WORK=$(mktemp -d 2>/dev/null || echo "${TMPDIR:-/tmp}/vendor-phaser-$$")
  mkdir -p "$WORK"; trap 'rm -rf "$WORK"' EXIT
  : > "$WORK/empty"
  [ -n "$(sha "$WORK/empty")" ] || { printf 'not_done\tnothing here computes a SHA-256 (sha256sum, shasum or openssl), so the download cannot be checked\n'; exit 3; }
  GOT=""; WHY=""
  if [ "$HAVE_CURL" = 1 ]; then
    if curl -fsSL --retry 2 "https://cdn.jsdelivr.net/npm/phaser@$PHASER_VERSION/dist/phaser.min.js" -o "$WORK/curl.js" 2>"$WORK/curl.log"; then
      if pinned "$WORK/curl.js"; then GOT="$WORK/curl.js"
      else WHY="the file from cdn.jsdelivr.net is not the pinned phaser@$PHASER_VERSION ($(size "$WORK/curl.js") bytes)"; fi
    else WHY="curl could not fetch phaser@$PHASER_VERSION/dist/phaser.min.js (offline?)"; fi
  fi
  if [ -z "$GOT" ] && [ "$HAVE_NPM" = 1 ]; then
    [ "$MODE" = curl ] && printf 'fetch\tnpm\n'
    printf '{"name":"vendor-phaser","private":true}\n' > "$WORK/package.json"
    # Its own cache: a sandbox can refuse writes to ~/.npm, and npm then fails before it fetches.
    echo "vendor-phaser: fetching Phaser from npm (about 30 MB). On a slow connection this can take a few minutes, with retries. Let it finish: do not move it to the background." >&2
    if ( cd "$WORK" && npm install --cache "$WORK/npm-cache" --loglevel=error --fetch-retries=4 --no-audit --no-fund --ignore-scripts \
           "phaser@$PHASER_VERSION" ) >"$WORK/npm.log" 2>&1; then
      if pinned "$WORK/node_modules/phaser/dist/phaser.min.js"; then GOT="$WORK/node_modules/phaser/dist/phaser.min.js"
      else WHY="the file in npm's phaser@$PHASER_VERSION is not the pinned one"; fi
    else WHY="npm could not fetch phaser@$PHASER_VERSION (offline?): $(grep -m1 -i error "$WORK/npm.log" || tail -1 "$WORK/npm.log")"; fi
  fi
  [ -n "$GOT" ] || { printf 'not_done\t%s\n' "$(printf '%s' "$WHY" | tr '\t\r\n' '   ')"; exit 4; }
  mkdir -p "$DEST/vendor" && cp "$GOT" "$OUT" || { echo "vendor-phaser: cannot write $GAME/vendor/phaser.min.js" >&2; exit 1; }
fi
printf 'file\t%s\t%s\n' "$GAME/vendor/phaser.min.js" "$(size "$OUT")"

PROV="$DEST/assets/provenance.yaml"
mkdir -p "$DEST/assets"
if [ -f "$PROV" ] && grep -q '^- path: vendor/phaser' "$PROV"; then
  printf 'origin\tkept\n'
else
  cat >> "$PROV" <<EOF || { echo "vendor-phaser: cannot write $GAME/assets/provenance.yaml" >&2; exit 1; }
- path: vendor/phaser.min.js
  origin: licensed
  source: {product: Phaser, version: "$PHASER_VERSION", url: https://phaser.io}
  licence: {id: MIT}
  tool: "vendor-phaser.sh: dist/phaser.min.js as published, sha256 $PHASER_SHA256"
  date: $(date +%Y-%m-%d)
  ships: true
EOF
  printf 'origin\tadded\n'
fi
exit 0
