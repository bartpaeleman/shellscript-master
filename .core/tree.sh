#!/usr/bin/env bash
# .core/tree.sh - Cross-Platform Directory Tree Viewer (macOS + QNAP + Linux)
# Based on UNIX TREE v2.3 (Dem Pilafian, Public Domain)

_TREE_CORE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
declare -F os_is_macos >/dev/null 2>&1 || source "$_TREE_CORE_DIR/os_detect.sh"
[[ -z "${UI_LINE:-}" ]] && source "$_TREE_CORE_DIR/ui.sh"

tree_run_dir() {
    local target_dir="${1:-}"
    local cwd
    cwd="$(pwd)"

    if [[ -z "$target_dir" ]]; then
        ui_clear_screen
        ui_header "DIRECTORY TREE" "Huidige map (pwd): ${CYAN}${cwd}${NC}"
        ui_info "Druk op [Enter] voor pwd, [Tab] voor autocomplete, of '0' om te annuleren."
        printf "\n"
        if ! ui_read_path target_dir "Startdirectory [${cwd}] (0 = annuleren)" "$cwd"; then
            ui_cancel_msg
            return 0
        fi
    fi

    if [[ "$target_dir" == "~" ]]; then
        target_dir="$HOME"
    elif [[ "$target_dir" == "~/"* ]]; then
        target_dir="${HOME}/${target_dir#\~/}"
    fi

    if [[ ! -d "$target_dir" ]]; then
        ui_err "Directory bestaat niet: $target_dir"
        return 1
    fi

    local resolved_dir
    resolved_dir="$(cd "$target_dir" 2>/dev/null && pwd)" || {
        ui_err "Geen toegang tot directory: $target_dir"
        return 1
    }

    if [[ -t 1 ]]; then
        printf "\n%b%s%b\n" "${CYAN}${BOLD}" "$resolved_dir" "${NC}"
    else
        printf "\n%s\n" "$resolved_dir"
    fi

    local tree_out=""
    tree_out="$(
        cd "$resolved_dir" 2>/dev/null || exit 1
        command ls -R 2>/dev/null \
            | grep ':$' \
            | grep -v '^\.:$' \
            | sed -e 's/:$//' -e 's/[^-][^\/]*\//--/g' -e 's/^/   /' -e 's/-/|/' \
            || true
    )"

    if [[ -z "$tree_out" ]]; then
        printf "   -> no sub-directories\n"
    else
        printf "%s\n" "$tree_out"
    fi
    printf "\n"
    return 0
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    tree_run_dir "${1:-}"
fi
