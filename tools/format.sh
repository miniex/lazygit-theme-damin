#!/bin/sh
# Format shell scripts (shfmt) and the theme YAML (yamlfmt).
set -e

cd "$(dirname "$0")/.."

if ! command -v shfmt >/dev/null 2>&1; then
    echo "missing required tool: shfmt" >&2
    exit 1
fi

shfmt -w -i 4 -ci -bn -s install.sh tools/format.sh tools/lint.sh

# Theme YAML — optional; format settings in .yamlfmt.
if command -v yamlfmt >/dev/null 2>&1; then
    yamlfmt damin.yml
    echo "damin.yml: formatted (yamlfmt)"
else
    echo "damin.yml: yamlfmt not found — skipped (brew install yamlfmt)"
fi
