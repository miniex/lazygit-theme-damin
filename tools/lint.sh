#!/bin/sh
# Lint shell scripts (shfmt + shellcheck) and the theme YAML (yamlfmt).
# shfmt/shellcheck required; yamlfmt optional (falls back to a parse check).
set -e

cd "$(dirname "$0")/.."

missing=
for tool in shfmt shellcheck; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        missing="$missing $tool"
    fi
done

if [ -n "$missing" ]; then
    echo "missing required tool(s):$missing" >&2
    echo "install via your package manager (brew/apt/cargo/etc.)" >&2
    exit 1
fi

shfmt -d -i 4 -ci -bn -s install.sh tools/format.sh tools/lint.sh
shellcheck install.sh tools/format.sh tools/lint.sh

# Parse-only YAML check — the fallback when yamlfmt is not installed.
check_yaml() {
    if command -v ruby >/dev/null 2>&1; then
        ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$1"
        echo "$1: valid YAML (ruby)"
        return 0
    fi
    for py in python3 python3.13 python3.12 python3.11 python; do
        if command -v "$py" >/dev/null 2>&1 && "$py" -c 'import yaml' 2>/dev/null; then
            "$py" -c 'import sys, yaml; yaml.safe_load(open(sys.argv[1]))' "$1"
            echo "$1: valid YAML ($py)"
            return 0
        fi
    done
    echo "$1: YAML check skipped (install ruby, or PyYAML for your python3)"
    return 0
}

# Theme YAML — yamlfmt -lint checks formatting and validity.
if command -v yamlfmt >/dev/null 2>&1; then
    if yamlfmt -lint damin.yml; then
        echo "damin.yml: formatted + valid (yamlfmt)"
    else
        echo "damin.yml: formatting drift — run ./tools/format.sh" >&2
        exit 1
    fi
else
    echo "damin.yml: yamlfmt not found — install with 'brew install yamlfmt'"
    check_yaml damin.yml
fi
