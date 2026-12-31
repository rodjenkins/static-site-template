#!/usr/bin/env bash
# Starts the local site on container start (postStartCommand): one CSS
# build, then the Tailwind watcher and Caddy in the background, logging to
# /tmp. Safe to run again: a process that is already running is left alone.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

CSS_IN=src/input.css
CSS_OUT=site/assets/css/site.css

tailwindcss -i "$CSS_IN" -o "$CSS_OUT" --minify >/tmp/tailwind-build.log 2>&1

# --watch=always keeps watching with no stdin (plain --watch exits when
# stdin closes, which it does in the background).
WATCH=(tailwindcss -i "$CSS_IN" -o "$CSS_OUT" --watch=always)
# -xf: the whole command line must match, so a shell that merely mentions
# it doesn't count.
if pgrep -xf "${WATCH[*]}" >/dev/null; then
  echo "tailwind watcher already running"
else
  setsid -f "${WATCH[@]}" </dev/null >/tmp/tailwind-watch.log 2>&1
  echo "tailwind watcher started (log /tmp/tailwind-watch.log)"
fi

if pgrep -x caddy >/dev/null; then
  echo "caddy already running"
else
  SITE_ROOT="$ROOT/site" setsid -f caddy run --config "$ROOT/.devcontainer/Caddyfile" --adapter caddyfile \
    </dev/null >/tmp/caddy.log 2>&1
  echo "caddy started on http://localhost:8080 (log /tmp/caddy.log)"
fi
