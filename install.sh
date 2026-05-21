#!/bin/sh
# Bootstrap installer for miniex/lazygit-theme-damin.
# Run: sh -c "$(curl -fsSL https://raw.githubusercontent.com/miniex/lazygit-theme-damin/main/install.sh)"
# Or:  sh install.sh   (in-place from a clone)
set -eu

RAW_URL="https://raw.githubusercontent.com/miniex/lazygit-theme-damin/main"
THEME_FILE="damin.yml"
MARKER="lazygit-theme-damin"

if [ -t 1 ]; then
    RESET=$(printf '\033[0m')
    BOLD=$(printf '\033[1m')
    DIM=$(printf '\033[2m')
    SKY=$(printf '\033[38;2;152;171;204m')
    PINK=$(printf '\033[38;2;232;144;176m')
    SKY2=$(printf '\033[38;2;181;197;222m')
    PINK2=$(printf '\033[38;2;245;178;200m')
    YELLOW=$(printf '\033[33m')
    RED=$(printf '\033[31m')
else
    RESET=''
    BOLD=''
    DIM=''
    SKY=''
    PINK=''
    SKY2=''
    PINK2=''
    YELLOW=''
    RED=''
fi

banner() {
    printf '\n'
    printf '   %s%s╭──────────────────────────────────────────────╮%s\n' "$SKY" "$BOLD" "$RESET"
    printf '   %s%s│  %sminiex/lazygit-theme-damin%s%s%s                  %s%s│%s\n' \
        "$SKY" "$BOLD" "$PINK" "$RESET" "$SKY" "$BOLD" "$SKY" "$BOLD" "$RESET"
    printf '   %s%s│  %slazygit theme installer%s%s%s                     %s%s│%s\n' \
        "$SKY2" "$BOLD" "$PINK2" "$RESET" "$SKY2" "$BOLD" "$SKY2" "$BOLD" "$RESET"
    printf '   %s%s╰──────────────────────────────────────────────╯%s\n' "$PINK" "$BOLD" "$RESET"
    printf '\n'
}

step() { printf '\n%s%s▸ %s%s\n' "$BOLD" "$SKY" "$1" "$RESET"; }
info() { printf '  %sℹ%s  %s\n' "$SKY" "$RESET" "$1"; }
ok() { printf '  %s✓%s  %s\n' "$PINK" "$RESET" "$1"; }
warn() { printf '  %s⚠%s  %s\n' "$YELLOW" "$RESET" "$1"; }
err() { printf '  %s✗%s  %s\n' "$RED" "$RESET" "$1" >&2; }

# /dev/tty so prompts survive `curl | sh`.
read_answer() {
    answer=''
    if { read -r answer </dev/tty; } 2>/dev/null; then
        return 0
    fi
    if read -r answer 2>/dev/null; then
        return 0
    fi
    answer=''
    return 0
}

prompt_yes() {
    printf '  %s?%s  %s %s[y/N]%s ' "$PINK" "$RESET" "$1" "$DIM" "$RESET"
    read_answer
    case "$answer" in
        [yY] | [yY][eE][sS]) return 0 ;;
        *) return 1 ;;
    esac
}

backup_path() { printf '%s.backup.%s' "$1" "$(date +%Y%m%d-%H%M%S)"; }

fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1" -o "$2"
    else
        wget -qO "$2" "$1"
    fi
}

# Mirrors lazygit's own config-dir resolution.
lazygit_config_dir() {
    if [ -n "${CONFIG_DIR:-}" ]; then
        printf '%s' "$CONFIG_DIR"
    elif [ -n "${XDG_CONFIG_HOME:-}" ]; then
        printf '%s/lazygit' "$XDG_CONFIG_HOME"
    elif [ "$(uname -s)" = "Darwin" ]; then
        printf '%s/Library/Application Support/lazygit' "$HOME"
    else
        printf '%s/.config/lazygit' "$HOME"
    fi
}

banner

step "Pre-flight checks"
have_fetcher=0
command -v curl >/dev/null 2>&1 && {
    ok "curl"
    have_fetcher=1
}
command -v wget >/dev/null 2>&1 && {
    ok "wget"
    have_fetcher=1
}

if command -v lazygit >/dev/null 2>&1; then
    lazygit_version=$(lazygit --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || printf '')
    ok "lazygit ${lazygit_version:-installed}"
else
    warn "lazygit not installed — install lazygit before launching"
fi

CONFIG_DIR_RESOLVED=$(lazygit_config_dir)
THEME_DEST="$CONFIG_DIR_RESOLVED/$THEME_FILE"
CONF_FILE="$CONFIG_DIR_RESOLVED/config.yml"
info "config dir: $CONFIG_DIR_RESOLVED"

# Detect an in-place run from a clone. Trust $0 only when it's a real file —
# under `sh -c` / `curl | sh` it is just `sh` and would falsely match CWD.
IN_PLACE=0
LOCAL_THEME=''
if [ -f "$0" ]; then
    SCRIPT_DIR=$(cd "$(dirname "$0")" 2>/dev/null && pwd || printf '')
    if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/$THEME_FILE" ]; then
        IN_PLACE=1
        LOCAL_THEME="$SCRIPT_DIR/$THEME_FILE"
        info "running in-place from $SCRIPT_DIR"
    fi
fi

if [ "$IN_PLACE" -eq 0 ] && [ "$have_fetcher" -eq 0 ]; then
    err "neither curl nor wget found — install one, or clone the repo and rerun"
    exit 1
fi

# place_theme <dest> — copy from the clone, or fetch from the network.
place_theme() {
    if [ "$IN_PLACE" -eq 1 ]; then
        cp "$LOCAL_THEME" "$1"
    else
        fetch "$RAW_URL/$THEME_FILE" "$1"
    fi
}

step "Install theme"
mkdir -p "$CONFIG_DIR_RESOLVED"

# lazygit drops an empty config.yml stub on first run — treat size-0 as "none".
if [ ! -s "$CONF_FILE" ]; then
    STATE=activated
    if [ -e "$CONF_FILE" ]; then
        info "config.yml is empty — writing the theme into it"
    else
        info "no config.yml yet — writing the theme as config.yml"
    fi
    place_theme "$CONF_FILE"
    ok "theme written → $CONF_FILE"
elif grep -q "$MARKER" "$CONF_FILE" 2>/dev/null; then
    STATE=already
    ok "config.yml already carries the damin theme"
else
    STATE=wiring
    info "an existing config.yml is here — it will be left untouched"
    if [ -e "$THEME_DEST" ]; then
        bk=$(backup_path "$THEME_DEST")
        if [ ! -r /dev/tty ]; then
            mv "$THEME_DEST" "$bk"
            ok "non-interactive — moved existing $THEME_FILE to $bk"
        elif prompt_yes "Replace existing $THEME_DEST? (backup → $bk)"; then
            mv "$THEME_DEST" "$bk"
            ok "existing $THEME_FILE moved to $bk"
        else
            err "aborted — $THEME_FILE already exists at $THEME_DEST"
            exit 1
        fi
    fi
    place_theme "$THEME_DEST"
    ok "theme written → $THEME_DEST"
fi

step "Activate"
case "$STATE" in
    activated)
        ok "the theme is live — config.yml is the damin theme"
        info "add any other lazygit settings to that same file as usual"
        ;;
    already)
        ok "nothing to do — the damin theme is already in config.yml"
        ;;
    wiring)
        info "your config.yml was kept as-is. Activate the theme one of two ways:"
        printf '\n'
        printf '    %s1%s  merge — copy the %sgui:%s block from\n' "$PINK" "$RESET" "$BOLD" "$RESET"
        printf '          %s%s%s into your config.yml\n' "$DIM" "$THEME_DEST" "$RESET"
        printf '    %s2%s  LG_CONFIG_FILE — keep it separate; in your shell rc add:\n' "$PINK" "$RESET"
        printf '          %sexport LG_CONFIG_FILE="%s,%s"%s\n' \
            "$DIM" "$CONF_FILE" "$THEME_DEST" "$RESET"
        printf '          %s(lazygit merges the listed files left-to-right)%s\n' "$DIM" "$RESET"
        ;;
esac

step "Done"
ok "miniex/lazygit-theme-damin installed"
printf '\n  %sNext:%s\n' "$BOLD" "$RESET"
printf '    %s•%s launch %s%slazygit%s — the damin palette loads on start\n' \
    "$PINK" "$RESET" "$SKY" "$BOLD" "$RESET"
printf '    %s•%s pair with %s%sminiex/btop-theme-damin%s + %s%sfish-theme-damin%s for the matched set\n' \
    "$PINK" "$RESET" "$SKY" "$BOLD" "$RESET" "$SKY" "$BOLD" "$RESET"
printf '    %s•%s tweak the palette anytime — the theme is plain YAML in %s%sdamin.yml%s\n\n' \
    "$PINK" "$RESET" "$SKY" "$BOLD" "$RESET"
