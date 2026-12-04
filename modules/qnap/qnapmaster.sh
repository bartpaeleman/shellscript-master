#!/usr/bin/env bash
# modules/qnap/qnapmaster.sh - QNAP-specific hooks & maintenance

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck source=.core/os_detect.sh
[[ -z "${OS_TYPE:-}" ]] && source "$ROOT_DIR/.core/os_detect.sh"
source "$ROOT_DIR/.core/ui.sh"
source "$ROOT_DIR/.core/aliases.sh"
source "$ROOT_DIR/.core/tree.sh"

qnap_container_status() {
    echo "=== QNAP Container Station Status ==="
    if command -v docker >/dev/null 2>&1; then
        docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Image}}"
    elif command -v system-docker >/dev/null 2>&1; then
        system-docker ps -a
    else
        echo "Docker / Container Station CLI not found."
    fi
}

qnap_share_cleanup() {
    echo "=== QNAP Share Cleanup (@Recycle / .@__thumb) ==="
    local share_root="/share"
    if [[ ! -d "$share_root" ]]; then
        echo "No /share directory found (not running on QNAP?)."
        return 1
    fi
    echo "Scanning $share_root for @Recycle and .@__thumb directories..."
    find "$share_root" -maxdepth 3 \( -name "@Recycle" -o -name ".@__thumb" \) -exec du -sh {} + 2>/dev/null || true
    read -rp "Purge @Recycle contents? [y/N]: " ans
    if [[ "$ans" =~ ^[Yy]$ ]]; then
        find "$share_root" -maxdepth 3 -name "@Recycle" -exec rm -rf {}/* + 2>/dev/null || true
        echo "Cleanup complete."
    else
        echo "Skipped."
    fi
}

qnap_entware_update() {
    echo "=== QNAP Entware (opkg) Update ==="
    if command -v opkg >/dev/null 2>&1; then
        opkg update && opkg upgrade
    else
        echo "opkg (Entware) not installed."
        return 1
    fi
}

_qnap_editor() {
    if command -v nano >/dev/null 2>&1; then echo "nano"
    elif command -v vim >/dev/null 2>&1; then echo "vim"
    else echo "vi"
    fi
}

_qnap_backup_file() {
    local f="$1"
    local ts; ts="$(date +%Y%m%d-%H%M%S)"
    local bak="${f}.bak.${ts}"
    if [[ -w "$(dirname "$f")" && -w "$f" ]]; then
        cp -p "$f" "$bak" && ui_ok "Backup: $bak"
    elif command -v sudo >/dev/null 2>&1 && [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
        sudo cp -p "$f" "$bak" && ui_ok "Backup (sudo): $bak"
    else
        ui_err "Cannot create backup for $f (permission denied)."
        return 1
    fi
}

_qnap_extract_scripter_blocks() {
    local src="$1"
    awk '
        /# >>> scripter(-[a-zA-Z0-9_]+)? >>>/ { in_blk=1; print; next }
        /# <<< scripter(-[a-zA-Z0-9_]+)? <<</ { if (in_blk) { print; in_blk=0 }; next }
        in_blk { print }
    ' "$src"
}

_qnap_write_block_to_target() {
    local block_file="$1" dest="$2"
    _qnap_backup_file "$dest" || return 1
    local tmp; tmp="$(mktemp)"
    awk '
        /# >>> scripter(-[a-zA-Z0-9_]+)? >>>/ { skip=1; next }
        /# <<< scripter(-[a-zA-Z0-9_]+)? <<</ { skip=0; next }
        !skip { print }
    ' "$dest" > "$tmp"
    printf "\n" >> "$tmp"
    cat "$block_file" >> "$tmp"
    if [[ -w "$dest" ]]; then
        mv "$tmp" "$dest"
        ui_ok "Scripter-blok weggeschreven naar $dest"
    elif command -v sudo >/dev/null 2>&1 && [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
        sudo mv "$tmp" "$dest"
        ui_ok "Scripter-blok (sudo) weggeschreven naar $dest"
    else
        rm -f "$tmp"
        ui_err "Geen schrijfrechten voor $dest."
        return 1
    fi
}

_qnap_copy_block_to_sessions() {
    local src="$1"
    ui_clear_screen
    ui_header "KOPIEER SCRIPTER-BLOK NAAR SESSION FILES" "Bron: ${CYAN}${src}${NC}"

    local block_tmp; block_tmp="$(mktemp)"
    _qnap_extract_scripter_blocks "$src" > "$block_tmp"
    if [[ ! -s "$block_tmp" ]]; then
        rm -f "$block_tmp"
        ui_warn "Geen scripter-blok (# >>> scripter... >>>) gevonden in $src."
        ui_pause
        return 0
    fi

    local cur_user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
    local cur_uid="${EUID:-$(id -u 2>/dev/null || echo 1000)}"
    local cur_shell="${SHELL##*/}"
    [[ -z "$cur_shell" ]] && cur_shell="sh"

    local writable_sessions=()
    local f
    for f in /root/.profile /root/.bashrc /etc/profile /etc/bashrc; do
        if [[ -f "$f" && -w "$f" ]]; then
            writable_sessions+=("$f")
        fi
    done

    if [[ ${#writable_sessions[@]} -eq 0 ]]; then
        rm -f "$block_tmp"
        ui_warn "Geen beschrijfbare (WRITABLE) SESSION files gevonden voor account '${cur_user}'."
        ui_pause
        return 0
    fi

    # Bepaal de meest ideale keuze voor dit QNAP-systeem en huidige account
    local ideal_file=""
    local pref_list=()
    if [[ "$cur_uid" -eq 0 ]]; then
        pref_list=(/root/.profile /root/.bashrc /etc/profile /etc/bashrc)
    else
        pref_list=(/etc/profile /etc/bashrc /root/.profile /root/.bashrc)
    fi
    local pf wf
    for pf in "${pref_list[@]}"; do
        for wf in "${writable_sessions[@]}"; do
            if [[ "$wf" == "$pf" ]]; then
                ideal_file="$wf"
                break 2
            fi
        done
    done

    ui_info "Account: ${CYAN}${cur_user}${NC} (UID ${cur_uid}, shell: ${cur_shell})"
    if [[ -n "$ideal_file" ]]; then
        ui_info "Ideale keuze: ${GREEN}${ideal_file}${NC}"
    fi
    printf "\n"

    local idx=1
    local tag
    for wf in "${writable_sessions[@]}"; do
        tag="${GREEN}[WRITABLE]${NC}"
        if [[ "$wf" == "$ideal_file" ]]; then
            tag="${tag} ${CYAN}[AANBEVOLEN]${NC}"
        fi
        printf "  %b%2d)%b %-20s %b\n" "${CYAN}${BOLD}" "$idx" "${NC}" "$wf" "$tag"
        ((idx++))
    done
    printf "  %b A)%b Alle bovenstaande WRITABLE session files\n" "${CYAN}${BOLD}" "${NC}"
    printf "  %b 0)%b Terug\n\n" "${CYAN}${BOLD}" "${NC}"

    local sel=""
    ui_prompt_input sel "Kies doel(en) (bijv. 1, 1 2, 1,2 of A)" || { rm -f "$block_tmp"; return 0; }

    local targets=()
    if [[ "$sel" == "A" || "$sel" == "a" ]]; then
        targets=("${writable_sessions[@]}")
    else
        local clean_sel="${sel//,/ }"
        local token
        for token in $clean_sel; do
            if [[ "$token" =~ ^[0-9]+$ ]] && [[ "$token" -ge 1 && "$token" -le ${#writable_sessions[@]} ]]; then
                targets+=("${writable_sessions[$((token-1))]}")
            else
                ui_warn "Ongeldige keuze genegeerd: $token"
            fi
        done
    fi

    if [[ ${#targets[@]} -eq 0 ]]; then
        rm -f "$block_tmp"
        ui_cancel_msg
        ui_pause
        return 0
    fi

    local t
    for t in "${targets[@]}"; do
        _qnap_write_block_to_target "$block_tmp" "$t"
    done
    rm -f "$block_tmp"
    ui_pause
}

_qnap_file_actions() {
    local target="$1"
    while true; do
        ui_clear_screen
        ui_header "QNAP FILE ACTIONS" "Target: ${CYAN}${target}${NC}"
        ui_item "1" "Openen & bewerken in editor" "Met automatische .bak backup"
        ui_item "2" "Toon huidige scripter-regels" "Preview met regelnummers"
        ui_item "3" "Verwijder scripter-blok"      "Veilige opschoning + backup"
        ui_item "4" "Kopieer scripter-blok naar SESSION" "Schrijf naar WRITABLE session file(s)"
        ui_item "0" "Terug"                        ""
        printf "\n"
        local act=""
        ui_read_menu_choice act "Choice"
        case "$act" in
            1)
                _qnap_backup_file "$target" || { ui_pause; continue; }
                local ed; ed="$(_qnap_editor)"
                if [[ -w "$target" ]]; then
                    "$ed" "$target"
                elif command -v sudo >/dev/null 2>&1 && [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
                    sudo "$ed" "$target"
                else
                    ui_err "No write permission for $target."
                fi
                ui_pause
                ;;
            2)
                ui_section "SCRIPTER REGELS IN $target"
                grep -n -E "scripter|SCRIPTER_HOME|scriptmaster" "$target" 2>/dev/null || ui_info "Geen scripter-regels gevonden."
                ui_pause
                ;;
            3)
                if ui_confirm_action "Verwijder scripter/scriptmaster blok uit $target?"; then
                    _qnap_backup_file "$target" || { ui_pause; continue; }
                    local tmp; tmp="$(mktemp)"
                    awk '
                        /# >>> scripter(-[a-zA-Z0-9_]+)? >>>/ { skip=1; next }
                        /# <<< scripter(-[a-zA-Z0-9_]+)? <<</ { skip=0; next }
                        !skip && $0 !~ /(scripter|SCRIPTER_HOME|scriptmaster)/ { print }
                    ' "$target" > "$tmp"
                    if [[ -w "$target" ]]; then
                        mv "$tmp" "$target"
                    elif command -v sudo >/dev/null 2>&1 && [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
                        sudo mv "$tmp" "$target"
                    else
                        rm -f "$tmp"
                        ui_err "Permission denied."
                    fi
                    ui_ok "Scripter-blok verwijderd uit $target."
                fi
                ui_pause
                ;;
            4)
                _qnap_copy_block_to_sessions "$target"
                ;;
            0|q|Q) break ;;
            *) ui_warn "Invalid choice."; ui_pause ;;
        esac
    done
}

qnap_persistence_scan() {
    ui_clear_screen
    ui_header "QNAP PERSISTENCE & PROFILE SCANNER" "System : ${CYAN}${OS_TYPE}${NC}"
    local candidates=()
    local f
    # Persistent locations
    for f in /share/Public/.bash_aliases /share/homes/*/.profile /share/homes/*/.bashrc /opt/etc/profile /opt/bin/scripter /etc/config/autorun.sh; do
        [[ -e "$f" || -L "$f" ]] && candidates+=("PERSISTENT|$f")
    done
    # Session / Volatile locations
    for f in /root/.profile /root/.bashrc /etc/profile /etc/bashrc /usr/local/bin/scripter /usr/bin/scripter; do
        [[ -e "$f" || -L "$f" ]] && candidates+=("SESSION|$f")
    done

    if [[ ${#candidates[@]} -eq 0 ]]; then
        ui_warn "Geen bekende QNAP profiel- of symlink-locaties gevonden op dit systeem."
        return 0
    fi

    local idx=1
    local files=()
    local entry ptype ppath found_tag perm_tag
    for entry in "${candidates[@]}"; do
        IFS='|' read -r ptype ppath <<< "$entry"
        if [[ -L "$ppath" ]] || grep -q -E "scripter|SCRIPTER_HOME|scriptmaster" "$ppath" 2>/dev/null; then
            found_tag="${GREEN}[GEVONDEN]${NC}"
        else
            found_tag="${DIM}[LEEG]${NC}"
        fi
        if [[ -w "$ppath" ]]; then
            perm_tag="${GREEN}[WRITABLE]${NC}"
        else
            perm_tag="${YELLOW}[SUDO REQUIRED]${NC}"
        fi
        printf "  %b%2d)%b [%-10s] %b %b %s\n" "${CYAN}${BOLD}" "$idx" "${NC}" "$ptype" "$found_tag" "$perm_tag" "$ppath"
        files+=("$ppath")
        ((idx++))
    done
    printf "  %b 0)%b Terug\n\n" "${CYAN}${BOLD}" "${NC}"

    local sel=""
    ui_prompt_input sel "Selecteer bestand [1-${#files[@]}]" || return 0
    if [[ "$sel" =~ ^[0-9]+$ ]] && [[ "$sel" -ge 1 && "$sel" -le ${#files[@]} ]]; then
        _qnap_file_actions "${files[$((sel-1))]}"
    else
        ui_cancel_msg
    fi
}

qnap_menu() {
    while true; do
        ui_clear_screen
        ui_header "QNAP MASTER" "System : ${CYAN}${OS_TYPE}${NC}"
        ui_item "1" "Container Station status"     "docker / system-docker ps"
        ui_item "2" "Share cleanup"                "@Recycle / .@__thumb"
        ui_item "3" "Entware update"               "opkg update && opkg upgrade"
        ui_item "4" "Persistence Scanner / Editor" "Scan & edit QNAP profiles/autorun"
        ui_item "5" "Alias Manager"                "Presets (PRD/DEV/TST, pyvenv) & custom"
        ui_item "6" "Directory Tree"               "Mappenstructuur (pwd of gekozen pad)"
        ui_item "0" "Terug"                        ""
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Choice"
        case "$choice" in
            1) ui_run_safe "Container Station status" qnap_container_status ;;
            2) ui_run_safe "QNAP Share cleanup" qnap_share_cleanup ;;
            3) ui_run_safe "Entware update" qnap_entware_update ;;
            4) ui_run_safe "Persistence Scanner" qnap_persistence_scan ;;
            5) alias_manager_menu ;;
            6) ui_run_safe "Directory Tree" tree_run_dir ;;
            0|q|Q) break ;;
            *) ui_warn "Invalid choice."; ui_pause ;;
        esac
    done
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "${1:-menu}" in
        containers|status) qnap_container_status ;;
        cleanup)           qnap_share_cleanup ;;
        entware|update)    qnap_entware_update ;;
        scan|persistence)  qnap_persistence_scan ;;
        aliases|alias)     alias_manager_menu ;;
        tree)              shift; tree_run_dir "${1:-}" ;;
        menu)              qnap_menu ;;
        --help|-h)
            echo "Usage: scripter -q {containers|cleanup|entware|persistence|aliases|tree [dir]|menu}"
            ;;
        *)
            echo "Unknown subcommand: $1"
            exit 1
            ;;
    esac
fi
