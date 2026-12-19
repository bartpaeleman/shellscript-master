#!/usr/bin/env bash
# modules/linux/linuxmaster.sh - Linux Server/Desktop System Manager (non-QNAP)

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck source=.core/os_detect.sh
[[ -z "${OS_TYPE:-}" ]] && source "$ROOT_DIR/.core/os_detect.sh"
source "$ROOT_DIR/.core/ui.sh"
source "$ROOT_DIR/.core/aliases.sh"
source "$ROOT_DIR/.core/persist.sh"

_linux_editor() {
    if command -v nano >/dev/null 2>&1; then echo "nano"
    elif command -v vim >/dev/null 2>&1; then echo "vim"
    else echo "vi"
    fi
}

_linux_sudo_prefix() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        printf ""
    elif command -v sudo >/dev/null 2>&1; then
        printf "sudo "
    else
        printf ""
    fi
}

_linux_run_priv() {
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        "$@"
    fi
}

# --- 1. BESTANDEN & MAPPEN ---
_files_inspect() {
    local target=""
    ui_read_path target "Pad (map of bestand, 0 = annuleer)" "$PWD" || return 0
    if [[ ! -e "$target" ]]; then
        ui_err "Pad bestaat niet: $target"
        ui_pause
        return 0
    fi
    if [[ -d "$target" ]]; then
        ls -lah "$target"
        printf "\n"
        du -sh "$target" 2>/dev/null || true
    else
        ls -lh "$target"
        file "$target" 2>/dev/null || true
    fi
}

_files_find() {
    local base="" pattern=""
    ui_read_path base "Zoekmap (0 = annuleer)" "$PWD" || return 0
    ui_prompt_input pattern "Naampatroon (bijv. *.log)" "*" || return 0
    find "$base" -maxdepth 4 -iname "$pattern" 2>/dev/null | head -n 50
}

_files_chmod() {
    local target="" mode=""
    ui_read_path target "Bestand of map (0 = annuleer)" || return 0
    [[ -z "$target" || ! -e "$target" ]] && { ui_err "Ongeldig pad."; return 1; }
    ui_prompt_input mode "Rechten (bijv. 644, 755, +x)" || return 0
    [[ -z "$mode" ]] && { ui_err "Geen rechten opgegeven."; return 1; }
    ui_confirm_action "chmod $mode '$target' uitvoeren?" || return 0
    chmod "$mode" "$target"
}

_files_chown() {
    local target="" owner=""
    ui_read_path target "Bestand of map (0 = annuleer)" || return 0
    [[ -z "$target" || ! -e "$target" ]] && { ui_err "Ongeldig pad."; return 1; }
    ui_prompt_input owner "Eigenaar[:groep] (bijv. $USER:$USER)" || return 0
    [[ -z "$owner" ]] && { ui_err "Geen eigenaar opgegeven."; return 1; }
    ui_confirm_action "chown $owner '$target' uitvoeren?" || return 0
    _linux_run_priv chown "$owner" "$target"
}

_files_archive() {
    local mode="" src="" dst=""
    ui_prompt_input mode "Actie: 1=inpakken (tar.gz), 2=uitpakken" "1" || return 0
    if [[ "$mode" == "1" ]]; then
        ui_read_path src "Bronbestand/-map (0 = annuleer)" || return 0
        [[ -z "$src" || ! -e "$src" ]] && { ui_err "Bron bestaat niet."; return 1; }
        ui_read_path dst "Doelarchief (.tar.gz, 0 = annuleer)" "${src%/}.tar.gz" || return 0
        tar -czf "$dst" -C "$(dirname "$src")" "$(basename "$src")"
        ui_ok "Archief aangemaakt: $dst"
    elif [[ "$mode" == "2" ]]; then
        ui_read_path src "Archiefbestand (0 = annuleer)" || return 0
        [[ -z "$src" || ! -f "$src" ]] && { ui_err "Archief bestaat niet."; return 1; }
        ui_read_path dst "Doelmap (0 = annuleer)" "$PWD" || return 0
        mkdir -p "$dst"
        tar -xzf "$src" -C "$dst"
        ui_ok "Uitgepakt naar: $dst"
    else
        ui_warn "Ongeldige keuze."
    fi
}

_files_view() {
    local target="" lines=""
    ui_read_path target "Bestand om te bekijken (0 = annuleer)" || return 0
    [[ -z "$target" || ! -f "$target" ]] && { ui_err "Bestand bestaat niet."; return 1; }
    ui_prompt_input lines "Aantal laatste regels (tail)" "40" || return 0
    tail -n "$lines" "$target"
}

linux_files_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX - BESTANDEN & MAPPEN"
        ui_item "1" "Mapinhoud"     "ls -lah + du -sh (padkeuze)"
        ui_item "2" "Zoeken"        "find op naampatroon"
        ui_item "3" "Rechten"       "chmod op bestand/map"
        ui_item "4" "Eigenaar"      "chown op bestand/map"
        ui_item "5" "Archief"       "tar.gz inpakken / uitpakken"
        ui_item "6" "Bekijken"      "tail van een bestand"
        ui_item "0" "Terug"         "Terug naar hoofdmenu"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) ui_run_safe "Mapinhoud bekijken" _files_inspect ;;
            2) ui_run_safe "Bestanden zoeken" _files_find ;;
            3) ui_run_safe "Rechten wijzigen (chmod)" _files_chmod ;;
            4) ui_run_safe "Eigenaar wijzigen (chown)" _files_chown ;;
            5) ui_run_safe "Archief beheren" _files_archive ;;
            6) ui_run_safe "Bestand bekijken" _files_view ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

# --- 2. GEBRUIKERS & GROEPEN ---
_users_list() {
    printf "%-18s %-6s %-22s %s\n" "GEBRUIKER" "UID" "HOME" "SHELL"
    ui_divider
    awk -F: '$3 >= 1000 || $3 == 0 { printf "%-18s %-6s %-22s %s\n", $1, $3, $6, $7 }' /etc/passwd
}

_users_sessions() {
    echo "=== Actieve sessies ==="
    who 2>/dev/null || true
    printf "\n=== Laatste logins ===\n"
    last -n 10 2>/dev/null || true
}

_users_groups() {
    local uname=""
    ui_prompt_input uname "Gebruikersnaam" "${USER:-$(id -un)}" || return 0
    id "$uname"
}

_users_create() {
    local uname=""
    ui_prompt_input uname "Nieuwe gebruikersnaam" || return 0
    [[ -z "$uname" ]] && { ui_err "Geen gebruikersnaam opgegeven."; return 1; }
    ui_confirm_action "Gebruiker '$uname' aanmaken (useradd -m)?" || return 0
    _linux_run_priv useradd -m -s /bin/bash "$uname"
    ui_ok "Gebruiker '$uname' aangemaakt."
}

_users_passwd() {
    local uname=""
    ui_prompt_input uname "Gebruikersnaam" "${USER:-$(id -un)}" || return 0
    [[ -z "$uname" ]] && { ui_err "Geen gebruikersnaam opgegeven."; return 1; }
    _linux_run_priv passwd "$uname"
}

_users_add_group() {
    local uname="" grp=""
    ui_prompt_input uname "Gebruikersnaam" || return 0
    ui_prompt_input grp "Groepsnaam (bijv. docker, sudo)" || return 0
    [[ -z "$uname" || -z "$grp" ]] && { ui_err "Gebruiker en groep zijn verplicht."; return 1; }
    ui_confirm_action "'$uname' toevoegen aan groep '$grp'?" || return 0
    _linux_run_priv usermod -aG "$grp" "$uname"
    ui_ok "'$uname' toegevoegd aan '$grp'."
}

linux_users_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX - GEBRUIKERS & GROEPEN"
        ui_item "1" "Overzicht"     "Gebruikers (UID 0 & >=1000)"
        ui_item "2" "Sessies"       "who & laatste logins"
        ui_item "3" "Groepen"       "id / groepen van gebruiker"
        ui_item "4" "Aanmaken"      "Nieuwe gebruiker (useradd -m)"
        ui_item "5" "Wachtwoord"    "Wachtwoord wijzigen (passwd)"
        ui_item "6" "Groep koppel"  "usermod -aG gebruiker groep"
        ui_item "0" "Terug"         "Terug naar hoofdmenu"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) ui_run_safe "Gebruikersoverzicht" _users_list ;;
            2) ui_run_safe "Sessies bekijken" _users_sessions ;;
            3) ui_run_safe "Groepen bekijken" _users_groups ;;
            4) ui_run_safe "Gebruiker aanmaken" _users_create ;;
            5) ui_run_safe "Wachtwoord wijzigen" _users_passwd ;;
            6) ui_run_safe "Gebruiker aan groep toevoegen" _users_add_group ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

# --- 3. NETWERK & VERBINDINGEN ---
_net_interfaces() {
    if command -v ip >/dev/null 2>&1; then
        ip -br address
    else
        ifconfig 2>/dev/null || ui_err "Geen 'ip' of 'ifconfig' gevonden."
    fi
}

_net_ports() {
    if command -v ss >/dev/null 2>&1; then
        ss -tulnp 2>/dev/null || ss -tuln
    elif command -v netstat >/dev/null 2>&1; then
        netstat -tulnp 2>/dev/null || netstat -tuln
    else
        ui_err "Geen 'ss' of 'netstat' gevonden."
    fi
}

_net_routes() {
    if command -v ip >/dev/null 2>&1; then
        ip route
    else
        route -n 2>/dev/null || ui_err "Geen route-tool gevonden."
    fi
}

_net_ping() {
    local host=""
    ui_prompt_input host "Host of IP voor ping" "1.1.1.1" || return 0
    ping -c 4 "$host"
}

_net_dns() {
    local host=""
    ui_prompt_input host "Domeinnaam voor DNS-lookup" "example.com" || return 0
    if command -v getent >/dev/null 2>&1; then
        getent hosts "$host"
    elif command -v dig >/dev/null 2>&1; then
        dig +short "$host"
    elif command -v nslookup >/dev/null 2>&1; then
        nslookup "$host"
    else
        ui_err "Geen DNS-tool gevonden."
    fi
}

_net_firewall() {
    if command -v ufw >/dev/null 2>&1; then
        _linux_run_priv ufw status verbose
    elif command -v firewall-cmd >/dev/null 2>&1; then
        _linux_run_priv firewall-cmd --state
    elif command -v iptables >/dev/null 2>&1; then
        _linux_run_priv iptables -L -n --line-numbers
    else
        ui_warn "Geen bekende firewall-CLI (ufw/firewalld/iptables) gevonden."
    fi
}

linux_network_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX - NETWERK & VERBINDINGEN"
        ui_item "1" "Interfaces"    "IP-adressen (ip -br a)"
        ui_item "2" "Open poorten"  "Luisterende sockets (ss -tulnp)"
        ui_item "3" "Routes"        "Routingtabel (ip route)"
        ui_item "4" "Ping"          "Connectiviteitstest (4x)"
        ui_item "5" "DNS-lookup"    "getent / dig / nslookup"
        ui_item "6" "Firewall"      "ufw / firewalld / iptables"
        ui_item "0" "Terug"         "Terug naar hoofdmenu"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) ui_run_safe "Interfaces tonen" _net_interfaces ;;
            2) ui_run_safe "Open poorten tonen" _net_ports ;;
            3) ui_run_safe "Routingtabel tonen" _net_routes ;;
            4) ui_run_safe "Ping uitvoeren" _net_ping ;;
            5) ui_run_safe "DNS-lookup uitvoeren" _net_dns ;;
            6) ui_run_safe "Firewallstatus bekijken" _net_firewall ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

# --- 4. CRONTAB & GEPLANDE TAKEN ---
_cron_show() {
    crontab -l 2>/dev/null || ui_info "Geen crontab ingesteld voor ${USER:-$(id -un)}."
}

_cron_edit() {
    EDITOR="$(_linux_editor)" crontab -e
}

_cron_backup() {
    local dst=""
    local def_path="$HOME/crontab-$(date +%Y%m%d-%H%M%S).bak"
    ui_read_path dst "Back-up bestand (0 = annuleer)" "$def_path" || return 0
    crontab -l > "$dst"
    ui_ok "Crontab opgeslagen naar: $dst"
}

_cron_restore() {
    local src=""
    ui_read_path src "Back-up bestand om te herstellen (0 = annuleer)" || return 0
    [[ -z "$src" || ! -f "$src" ]] && { ui_err "Bestand bestaat niet."; return 1; }
    ui_confirm_action "Huidige crontab vervangen door '$src'?" || return 0
    crontab "$src"
    ui_ok "Crontab hersteld vanuit: $src"
}

_cron_system() {
    echo "=== /etc/cron.d ==="
    ls -la /etc/cron.d 2>/dev/null || true
    if command -v systemctl >/dev/null 2>&1; then
        printf "\n=== Systemd timers ===\n"
        systemctl list-timers --no-pager 2>/dev/null | head -n 25 || true
    fi
}

linux_cron_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX - CRONTAB & GEPLANDE TAKEN"
        ui_item "1" "Crontab tonen" "crontab -l"
        ui_item "2" "Bewerken"      "crontab -e"
        ui_item "3" "Back-up"       "Crontab opslaan naar bestand"
        ui_item "4" "Herstellen"    "Crontab laden uit bestand"
        ui_item "5" "Systeem-cron"  "/etc/cron.d & systemd timers"
        ui_item "0" "Terug"         "Terug naar hoofdmenu"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) ui_run_safe "Crontab tonen" _cron_show ;;
            2) ui_run_safe "Crontab bewerken" _cron_edit ;;
            3) ui_run_safe "Crontab back-uppen" _cron_backup ;;
            4) ui_run_safe "Crontab herstellen" _cron_restore ;;
            5) ui_run_safe "Systeem-cron bekijken" _cron_system ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

# --- 5. SYSTEEM, SERVICES & DISK ---
_sys_overview() {
    echo "Host   : $(hostname -f 2>/dev/null || hostname)"
    echo "Kernel : $(uname -r)"
    echo "Uptime : $(uptime -p 2>/dev/null || uptime)"
    printf "\n=== Geheugen ===\n"
    free -h 2>/dev/null || true
    printf "\n=== CPU Load ===\n"
    uptime
}

_sys_disk() {
    df -hT -x tmpfs -x devtmpfs 2>/dev/null || df -h
    if command -v lsblk >/dev/null 2>&1; then
        printf "\n=== Block devices ===\n"
        lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT
    fi
}

_sys_services() {
    if command -v systemctl >/dev/null 2>&1; then
        systemctl list-units --type=service --state=running --no-pager | head -n 30
    else
        ui_err "systemctl niet beschikbaar op dit systeem."
    fi
}

_sys_service_action() {
    command -v systemctl >/dev/null 2>&1 || { ui_err "systemctl niet beschikbaar."; return 1; }
    local svc="" act=""
    ui_prompt_input svc "Servicenaam (bijv. ssh, nginx, docker)" || return 0
    ui_prompt_input act "Actie (status/start/stop/restart)" "status" || return 0
    case "$act" in
        status) systemctl status "$svc" --no-pager ;;
        start|stop|restart)
            ui_confirm_action "systemctl $act $svc uitvoeren?" || return 0
            _linux_run_priv systemctl "$act" "$svc"
            ;;
        *) ui_err "Ongeldige actie: $act"; return 1 ;;
    esac
}

_sys_logs() {
    if command -v journalctl >/dev/null 2>&1; then
        journalctl -n 40 --no-pager
    else
        dmesg | tail -n 40
    fi
}

_sys_updates() {
    case "${PKG_MGR:-none}" in
        apt)
            _linux_run_priv apt-get update && apt list --upgradable 2>/dev/null | head -n 30
            ;;
        dnf)
            dnf check-update || true
            ;;
        apk)
            apk update && apk version -l '<'
            ;;
        *)
            ui_warn "Geen ondersteunde pakketbeheerder gedetecteerd (${PKG_MGR:-none})."
            ;;
    esac
}

linux_system_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX - SYSTEEM, SERVICES & DISK"
        ui_item "1" "Overzicht"     "Host, kernel, uptime, RAM"
        ui_item "2" "Schijfruimte"  "df -hT & lsblk"
        ui_item "3" "Services"      "Actieve systemd-services"
        ui_item "4" "Service"       "status/start/stop/restart"
        ui_item "5" "Systeemlogs"   "journalctl (laatste 40 regels)"
        ui_item "6" "Updates"       "Beschikbare pakketupdates"
        ui_item "0" "Terug"         "Terug naar hoofdmenu"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) ui_run_safe "Systeemoverzicht" _sys_overview ;;
            2) ui_run_safe "Schijfruimte tonen" _sys_disk ;;
            3) ui_run_safe "Actieve services tonen" _sys_services ;;
            4) ui_run_safe "Service beheren" _sys_service_action ;;
            5) ui_run_safe "Systeemlogs tonen" _sys_logs ;;
            6) ui_run_safe "Updates controleren" _sys_updates ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

# --- HOOFDMENU & CLI ---
linux_show_help() {
    printf "Usage: ./scripter +linux [submenu|info]\n"
    printf "Submenus: files | users | net | cron | sys | aliases | persist | info\n"
    printf "Zonder argumenten opent het interactieve hoofdmenu.\n"
}

linux_main_menu() {
    while true; do
        ui_clear_screen
        ui_header "LINUX SYSTEM MANAGER" \
            "Host: ${CYAN}$(hostname 2>/dev/null || echo linux)${NC} | PkgMgr: ${CYAN}${PKG_MGR:-none}${NC} | Root: ${CYAN}${IS_ROOT:-false}${NC}"
        ui_item "1" "Bestanden"     "Inspect, zoek, chmod, chown, tar"
        ui_item "2" "Gebruikers"    "Lijst, sessies, useradd, passwd"
        ui_item "3" "Netwerk"       "IP, poorten, routes, ping, DNS"
        ui_item "4" "Crontab"       "Toon, bewerk, back-up, timers"
        ui_item "5" "Systeem"       "Info, disk, services, logs, updates"
        ui_item "6" "Alias Manager" "Profielen, Presets & Legacy cleanup"
        ui_item "7" "Persistent"    "Shell, aliases & git credentials"
        ui_item "0" "Terug"         "Terug naar Scripter Hub"
        printf "\n"
        local choice=""
        ui_read_menu_choice choice "Keuze"
        case "$choice" in
            1) linux_files_menu ;;
            2) linux_users_menu ;;
            3) linux_network_menu ;;
            4) linux_cron_menu ;;
            5) linux_system_menu ;;
            6) alias_manager_menu ;;
            7) ui_run_safe "Persistentie configureren" persist_system ;;
            0|q|Q) return 0 ;;
            *) ui_warn "Ongeldige keuze: $choice"; ui_pause ;;
        esac
    done
}

case "${1:-}" in
    -h|--help|help) linux_show_help ;;
    files|file)     linux_files_menu ;;
    users|user)     linux_users_menu ;;
    net|network)    linux_network_menu ;;
    cron|crontab)   linux_cron_menu ;;
    sys|system)     linux_system_menu ;;
    aliases|alias)  alias_manager_menu ;;
    persist|persistent) persist_system ;;
    info)           _sys_overview ;;
    "")             linux_main_menu ;;
    *)
        ui_err "Onbekend submenu: '$1'."
        linux_show_help
        exit 1
        ;;
esac
