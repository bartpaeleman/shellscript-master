# Detailed Changes

## [1.2.0] - 2026-11-21

### `gitmaster` & Cloud Patch Applier: Volledig negeren van `*.patch` bestanden (`git_cloud_patch.sh`, `gitmaster.sh`, `apply-cloud-patch.sh`)
- **Oorzaak**: `git status --porcelain` plaatst bestandsnamen met spaties of haakjes (zoals `0001-Add-dash-kalender-dashboard-with-CSV-JSON-support (2).patch`) tussen dubbele aanhalingstekens (`?? "... (2).patch"`), waardoor `grep -v '\.patch$'` ze niet wegfilterde en onterecht een dirty-tree waarschuwing gaf. Ook submappen met alleen `.patch`-bestanden werden niet gefilterd.
- **`modules/common/git_cloud_patch.sh` & `apply-cloud-patch.sh`**: Helpers `_gcp_status_no_patches` / `status_no_patches` en `_gcp_stage_no_patches` toegevoegd op basis van `git status --porcelain -uall -- ':(top)' ':(top,exclude)*.patch' ':(top,exclude)*.PATCH'` (met POSIX `grep -iv '\.patch$'` + `grep -iv '\.patch"$'` fallback), `git add -A -- ':(top)' ':(top,exclude)*.patch'`, `git diff --cached --name-only` commit-check, `--exclude='*.patch'` / `--exclude='*.PATCH'` bij `git apply`, en `-e "*.PATCH"` bij `git clean`.
- **`modules/common/git/gitmaster.sh`**: `opt_quick_commit_push` en `opt_merge_to_main` bijgewerkt zodat `*.patch`-bestanden in doelrepositories zonder `.gitignore`-regel niet als dirty worden gemeld, niet worden gestasht en nooit per ongeluk worden gecommit.

### Directory Tree in `macmaster` & `qnapmaster` (`.core/tree.sh`, `macmanager.sh`, `qnapmaster.sh`, `scripter`)
- **`.core/tree.sh`**: Nieuwe gedeelde cross-platform directory tree helper (`tree_run_dir [dir]`, gebaseerd op UNIX TREE v2.3) met `ui_read_path` uit `.core/ui.sh` (standaard `pwd` bij `[Enter]`, `[Tab]` pad-autocomplete, tilde-expansie en `0`-annulering), subshell-veilige `cd`, `pipefail`-veilige afhandeling voor lege mappen (`-> no sub-directories`) en filtering van `.:` op GNU/BusyBox `ls -R`.
- **`modules/qnap/qnapmaster.sh`**: Optie `6) Directory Tree` toegevoegd aan `qnap_menu()` (via `ui_run_safe`) en CLI-subcommando `tree [dir]` (`./scripter -q tree [dir]`).
- **`modules/macos/macsystem/macmanager.sh`**: Optie `8) Directory Tree` toegevoegd aan `mac_menu()` (via `ui_run_safe`), CLI-subcommando `tree [dir]` (`./scripter -m tree [dir]`) en `show_help` bijgewerkt.
- **`scripter`**: `macmaster` CLI-routing bijgewerkt zodat subcommando's zonder los `.sh`-bestand (zoals `tree`, `crontab`, `cache`, `sweep`) netjes worden doorgestuurd naar `macmanager.sh`.

### `gitmaster` Cloud Patch Selector & 3-Way Apply (`modules/common/git_cloud_patch.sh`, `modules/common/git/gitmaster.sh`)
- **`modules/common/git_cloud_patch.sh`**: Nieuw cross-platform (`[UNI]`) modulebestand met `git_apply_cloud_patch([patch_file], [target_branch])`, geconverteerd vanuit `apply-cloud-patch.sh` (zonder top-level `set -euo pipefail`, `exit` vervangen door `return` voor `ui_run_safe`, Tab-autocomplete met `BASH_VERSION` + `-t 0` check, POSIX `sed` zonder `-E`, cross-platform `stat -f` / `date -r` fallback, `0`-annulering, branch-selector `N`/`M`/bestaand, dubbele `diff --git`-detectie, `git apply --check` + `--3way`, commit, push en auto-cleanup).
- **`modules/common/git/gitmaster.sh`**: `git_cloud_patch.sh` gesourced, optie `Apply .patch` toegevoegd aan `git_sub_workflow` (optie `4`) en `git_sub_branches` (optie `8`, binnen 28-rijen limiet), en CLI-subcommando `patch` / `apply-patch` (`./scripter -g patch [file] [branch]`) + `show_help` bijgewerkt (24 -> 25 functies).
- **`README.md` & `CHANGELOG.md`**: Functie-aantal bijgewerkt (24 -> 25), `Apply .patch` (`patch` / `apply-patch`) gedocumenteerd en versie gebumpt naar `1.2.0`.

### 28-Rijen Terminal Limiet & Categorische `gitmaster` Submenu's (`scripter`, `gitmaster.sh`, `AGENTS.md`, `README.md`)
- **`scripter`**: Hoofdmenu gecompacteerd met een 2-regelige banner, 2-koloms module-weergave per categorie en een 1-regelige utilities-balk (`P) Persist | D) Deps | H) Help | X) Exit`). Regelaantal teruggebracht van 40 naar 17 (macOS) en van 28 naar 11 (QNAP), met behoud van OS-filtering en `X) Exit` + `clear`.
- **`modules/common/git/gitmaster.sh`**: Platte 24-opties lijst (41 regels) opgesplitst in een compact hoofdmenu (10 regels) en 5 categorische submenu's (`Status, Diff & Log`, `Dagelijkse Workflow`, `Branches & Merging`, `Stash & Herstel`, `Remotes, Tags & Onderhoud`, elk 7–11 regels) + directe `Config & Token Setup`, met behoud van alle 24 functies en `Enter = 0` via `ui_read_menu_choice`.
- **`AGENTS.md` & `README.md`**: De 28-rijen terminal limiet (max. ~22–24 regels per menuscherm) vastgelegd als vaste ontwerpstandaard in `AGENTS.md` en de nieuwe `gitmaster` submenu-indeling gedocumenteerd in `README.md`.
- **Verification**: `bash -n scripter modules/common/git/gitmaster.sh` geslaagd; alle menuschermen op macOS én `OS_TYPE=QNAP` gemeten op `<= 24` regels.

### `gitmaster` Option 15 (`Delete Branch`) Numbered Selection & Scope Menu (`modules/common/git/gitmaster.sh`)
- Extracted shared `_collect_branches()` helper for both Option 6 (`opt_checkout`) and Option 15 (`opt_delete_branch`) with `git fetch --all --prune` and `[LOKAAL]` / `[REMOTE - origin]` / `[LOKAAL + REMOTE]` tags (Bash 3.2+ & QNAP compatible).
- Updated `opt_delete_branch` to display numbered branches (`1..N`) with `* [HUIDIG - beschermd]` and `[BESCHERMD]` markers, block deletion of active/`main`/`master` branches, and present a follow-up menu (`1` local `git branch -d` with explicit `[j/N]` confirmation for `-D`, `2` GitHub `git push origin --delete`, `3` both, `0` cancel with `Enter = 0`).
- **Verification (macOS & QNAP simulation)**: Verified `bash -n modules/common/git/gitmaster.sh`, `./scripter -g --help`, `OS_TYPE=QNAP ./scripter -g --help`, and `./scripter -g delete-branch` numbered listing + `Enter = 0` cancellation.

### Main Menu Exit (`X`/`x` + `clear`, No `Enter` Default) (`scripter`, `AGENTS.md`)
- **`scripter`**: Replaced `0) Afsluiten (Exit)` in `interactive_menu()` with `X) Exit`; empty `Enter` now reloads the main menu instead of exiting, and `X`/`x` clears the terminal (`ui_clear_screen` + `clear`) and exits with code `0`. Submenus and modules retain `0) Terug` with `Enter = 0` (`ui_read_menu_choice`).
- **`AGENTS.md`**: Documented the split between main menu (`X`/`x` Exit, no `Enter` default, `clear` on exit) and submenus/modules (`0) Terug`, `Enter = 0`).
- **Verification (macOS & QNAP simulation)**: Verified `bash -n scripter .core/ui.sh`, `./scripter --help`, and both `./scripter` and `OS_TYPE=QNAP ./scripter` (`X) Exit` shown, empty `Enter` reloads menu without exiting, `X`/`x` clears and exits `0`).

### Interactive Configuration Submenus for `geotrace` & `recon` (`cybermaster` & `networkmaster`)
- **`modules/macos/security/CYBER/geotrace` & `modules/macos/security/NETWORK/geotrace.sh`**: Added backwards-compatible CLI flags `-m`/`--max-hops`, `-w`/`--wait`, `-q`/`--queries`, `--resolve` (reverse-DNS per hop), `--json` (JSON array output), and `-h`/`--help`.
- **`modules/macos/security/cybermaster` & `modules/macos/security/NETWORK/network-master.sh`**: Replaced raw argument/target prompts in `geotrace` (Option 6 in `cybermaster`, Option 7 / Connectivity Option 3 in `networkmaster`) and `recon` (Option 7 in `cybermaster`) with interactive configuration & launch submenus using `.core/ui.sh` (`ui_clear_screen`, `ui_header`, `ui_item`, `ui_read_menu_choice` with `Enter = 0`, `ui_run_safe`), featuring live command preview, `[AAN]`/`[UIT]` boolean toggles, parameter validation, `R) Reset`, and a self-explanatory `Extra CLI-flags` help prompt (showing filtered `--help` flags, examples, `-`/`clear` to wipe, and `Enter`/`0` to return).
- **Documentation & Verification (macOS)**: Updated `README.md`; verified `bash -n`, `./scripter -n --help`, `geotrace --help`, and both interactive submenus (including `Extra CLI-flags` help screen via `./scripter -y` and `./scripter -n`) on macOS.

### Self-Healing Python Dependencies (`deps_ensure_python`) & `cybermaster` Output Dispatcher (`cyber_output_report`)
- **`.core/deps.sh` & `AGENTS.md`**: Added `deps_ensure_python` for fast, idempotent just-in-time import checking in `.dep/.venv/bin/python3` with `.dep/.venv.lock` (`mkdir` + `trap` cleanup) and automatic installation from `.dep/requirements.txt` when packages are missing. Connected to `cybermaster` (`run_python.sh`) and `intelmaster` (`threat-intel.sh`).
- **`modules/macos/security/CYBER/common/aliases.sh`, `modules/macos/security/cybermaster`, `README.md`**: Added `cyber_output_report` and `cyber_select_output_mode` (`1` screen-only via `glow`/`bat`/`rich.markdown` [default], `2` `.md` file export, `3` both, `0` cancel). Wired to `threatctx` (Option 3), `mailreport` (Option 8), and `cybermaster report` (`md`).
- **Verification (macOS)**: Verified `bash -n`, `python3 -m py_compile`, `./scripter -y --help`, and `cybermaster threatctx paeleman.com` in both Mode `1` (`MODE_1_OK`) and Mode `3` (`MODE_3_OK`).

### `cybermaster` & `intelmaster` Central `.dep/.venv` Migration & `threatctx` Pipeline Fix
- **`.dep/requirements.txt` & `.core/deps.sh`**: Created central `.dep/requirements.txt` combining `CYBER/requirements.txt`, `INTEL`/`core` Python dependencies, and `dnspython` (`requests`, `beautifulsoup4`, `rich`, `typer`, `httpx`, `scapy`, `mail-parser`, `pydantic`, `pyyaml`, `authheaders`, `dkimpy`, `python-dateutil`, `tldextract`, `cryptography`, `jinja2`, `weasyprint`, `dnspython`), and installed all packages into `.dep/.venv`. Updated `.core/deps.sh` (`MACOS_PYTHON_DEPS` and `deps_install_missing`) to create `.dep/.venv` and install `.dep/requirements.txt` automatically when missing.
- **`modules/macos/security/CYBER/common/run_python.sh` & `modules/macos/security/INTEL/threat-intel.sh`**: Removed per-module `.venv` creation/activation and removed the bare system `python3` fallback in `threat-intel.sh`; both strictly require and invoke the repo-local `.dep/.venv/bin/python3` (initializing via `.core/deps.sh install` if missing).
- **`modules/macos/security/CYBER/common/aliases.sh` & `modules/macos/security/cybermaster`**: Rewrote `threatctx` to run `enricher.py`, `risk_scorer.py`, and `reporter.py` sequentially via `mktemp` intermediate files with minimal-JSON fallback, and routed options 3 (`md`), 4 (`html`), and 5 (`pdf`) through `threatctx`.
- **`modules/macos/security/CYBER/scoring/risk_scorer.py`**: Added `--target` option and graceful fallback to a valid minimal `UnifiedSchema` JSON on empty or interactive stdin instead of exiting with code `1` (`Empty input received`).
- **Verification (macOS)**: Verified `.dep/.venv/bin/python3 -c "import httpx, typer, rich, dns, ..."` (`IMPORTS OK`), `./modules/macos/security/cybermaster threatctx paeleman.com` end-to-end (`report_paeleman.com.md` generated cleanly), and `risk_scorer.py` empty-stdin fallback.

### Core & Standards
- **AGENTS.md**: Added Git sync policy, layered documentation (`CHANGELOG.md` vs `.doc/DETAILEDCHANGES.md`), release-locking, silent startup pre-check, OS-parity/anti-regression rules, and mandatory pre-commit verification.
- **`.core/os_detect.sh`**: Added portable OS-abstraction wrappers (`os_sed_inplace`, `os_readlink_f`, `os_is_macos`, `os_is_qnap`, `os_is_linux`).
- **`scripter`**: Added `_startup_precheck()` for automatic `chmod +x` recovery, `.config/.env` initialization from `.config/.env.example`, and `.dep/.venv` directory/venv check.

### Universal Core Modules (`modules/common/`)
- Added unified, portable (Bash 3.2+ & GNU/Linux/QNAP) entrypoints using `.core/ui.sh` and `.core/os_detect.sh`:
  - `git/gitmaster.sh` (`+gitmaster` / `+git`)
  - `container/containermaster.sh` (`+containermaster` / `+container`)
  - `db/dbmaster.sh` (`+dbmaster` / `+db`)
  - `data/datamaster.sh` (`+datamaster` / `+data`)
  - `text/textmaster.sh` (`+textmaster` / `+text`)
  - `file/filemaster.sh` (`+filemaster` / `+file`)
  - `web/webmaster.sh` (`+webmaster` / `+web`)

### Persistence Fix (`.core/persist.sh` & `scripter`)
- Added explicit error reporting in `_upsert_rc_block()` when an RC file is not writable, plus clear `Added`/`Updated` status and block preview.
- Added `Press [Enter] to return to menu...` pause in `scripter` after `P) Make Persistent` so the output no longer flashes away.
- Verified `./scripter --persist` on macOS (`~/.zshrc` updated cleanly without duplicates).

### TUI Screen Reset & Full `gitmaster` Parity
- **`.core/ui.sh` & `scripter`**: Added `ui_clear_screen()` (`\033[2J\033[3J\033[H` with `clear` fallback) and `ui_pause()` so every menu transition starts cleanly at the top of the terminal.
- **`modules/common/git/gitmaster.sh`**: Restored all 23 options across Categories A–D (Info & Inspectie, Branching & Development, Cleanup & Maintenance, Fix & Emergency Recovery) with Bash 3.2+ & QNAP Linux compatibility and full CLI subcommand routing.

### Container Master (`modules/common/container/`)
- Restored all 10 functions (`list`, `logs` with `SIGINT` trap, `inspect` via `inspect_viewer.py`, `start`, `stop`, `restart`, `shell` with `/bin/bash` -> `/bin/sh` fallback, `create`/`stack`, `rm` with `--force`, `prune`).
- Added QNAP Container Station PATH support (`/share/CACHEDEV1_DATA/.qpkg/container-station/bin`) and macOS/Linux Docker daemon check.

### Audit & Restoration of `dbmaster`, `filemaster`, `datamaster`, `textmaster`, `webmaster`
- **`dbmaster`**: Added `mysqldump` `.sql.gz` backup and `db_stats.py` analyzer.
- **`filemaster`**: Restored bulk Python regex rename (with preview), `mkdirs` from file, `.zip`/`.tar.gz` archive, `.DS_Store`/empty-dir/MD5-duplicate cleanup, `compare`, `sync`, `csv` export, and `fzf` finder.
- **`datamaster`**: Restored ASCII CSV `table`, `delimiter` converter, `convert` (CSV/JSON/XML/YAML), `normalize`, and `deps` check (`pandas`, `pyyaml`).
- **`textmaster`**: Restored `text_stats.py`, `replace` (with `.bak` + `os_sed_inplace`), `diff`, `merge`, and `case` conversion.
- **`webmaster`**: Restored `scaffold` (assets, includes, config, `index.php`, `.gitignore`) and `generate_readme.py`.

### Strict OS Filtering (`scripter`)
- Filtered `interactive_menu()` and `show_help()` by `OS_TYPE` (`macOS` hides QNAP, `QNAP` hides macOS, `Linux` hides both) with `--all` override.
- Added `--force` guard for OS-mismatched CLI calls (e.g. `./scripter +qnapmaster` on macOS).

### Safe Prompts & Sync/Pull UX (`.core/ui.sh` & `gitmaster`)
- Added `ui_cancel_msg()`, `ui_prompt_input()`, and `ui_confirm_action()` to `.core/ui.sh` with universal `0`/`q`/`cancel` escape.
- Updated `gitmaster` Option 8 (`Sync / Pull`) with clear Standard Pull `[Default]` vs Rebase Pull descriptions and `0) Cancel`.
- Updated `gitmaster` interactive prompts and branch lists with `0) Cancel / Terug` and `[Cancelled] Geen wijzigingen uitgevoerd.`.

### Functional Menu Grouping & Dynamic Numbering (`scripter` & `.core/os_detect.sh`)
- Grouped `scripter` menu and `--help` functionally (`DEVELOPMENT & OPS`, `SYSTEEMBEHEER`, `BESTANDS- & DATABEHEER`, `NETWERK & CYBERSECURITY`, `MEDIA & MULTIMEDIA`, `UTILITIES & ONDERHOUD`) with `[UNI]`, `[MAC]`, `[QNAP]` labels.
- Added dynamic category (`cat_idx`) and sequential item (`item_idx`) numbering so empty categories are omitted without gaps.
- Updated `.core/os_detect.sh` to respect `OS_TYPE` environment overrides for simulation/testing.

### Universal `0` Navigation & `ui_run_safe` Error Handling
- **`.core/ui.sh`**: Added `ui_run_safe "<desc>" <cmd...>` try/catch wrapper and updated `ui_pause()` to `Druk op [Enter] of typ '0' om terug te keren...`.
- **`scripter`, `qnapmaster.sh`, and all 7 `modules/common/*` modules**: Standardized `0) Terug` / `0) Afsluiten (Exit)` and wrapped interactive actions in `ui_run_safe`.
- **`AGENTS.md`**: Added `0` navigation and `ui_run_safe` as permanent coding standards.

### Repository Rename (`shellscript-master`)
- Verified `origin` remote points to `https://github.com/bartpaeleman/shellscript-master.git` and confirmed no stale `unified-master-hub` references remain in tracked docs/scripts.

### OS-Scoped Dependency Filtering (`.core/deps.sh` & `.core/os_detect.sh`)
- Split dependencies into `COMMON_DEPS`, `MACOS_DEPS`, `QNAP_DEPS` (and `COMMON_PYTHON_DEPS` / `MACOS_PYTHON_DEPS`); `QNAP`/`Linux` now skip `MACOS_DEPS` unless `--all` is set.
- Added `/opt/bin:/opt/sbin` to `PATH` on QNAP for Entware (`opkg`) detection, `.dep/.venv/bin/pip` support, and clean `[INFO]` message when `opkg` is absent.

### Shortcodes & Complete `README.md` (`scripter`, `gitmaster`, `containermaster`, `README.md`)
- Added conflict-free shortcodes (`-g`, `-c`, `-b`, `-w`, `-m`, `-q`, `-f`, `-a`, `-t`, `-e`, `-n`, `-y`, `-i`, `-u`, `-v`, `-p`, `-k`) and `+switches` to `scripter` and `show_help()`.
- Added short subcommand aliases in `gitmaster.sh` (`st`, `df`, `sw`, `ci`, `sq`, `pr`, `bak`, `rst`) and `containermaster.sh` (`ls`, `lg`, `in`, `rs`, `sh`, `cleanup`).
- Rewrote `README.md` as a complete user manual for `shellscript-master`.

### QNAP Persistence & Profile Scanner / Editor (`modules/qnap/qnapmaster.sh`)
- Added `qnap_persistence_scan` (`scripter -q persistence`) scanning `[PERSISTENT]` (`/share/homes/*/.profile`, `/opt/etc/profile`, `/opt/bin/scripter`, `/etc/config/autorun.sh`) and `[SESSION]` (`/root/.*`, `/etc/.*`, `/usr/local/bin/scripter`, `/usr/bin/scripter`) locations.
- Added safe per-file actions: timestamped `.bak` backup, `sudo`-aware editing (`nano`/`vim`/`vi`), rule preview, and `# >>> scripter-hub >>>` block removal.

### Cross-Platform Alias Manager (`.core/aliases.sh`, `qnapmaster`, `macmaster`)
- Added `.core/aliases.sh` managing `# >>> scripter-aliases >>>` blocks with `.bak` backups, numbered listing/editing/deletion, and `read -e` Tab path-autocomplete.
- Added Presets Wizard: Webserver `prd`/`dev`/`tst` (`/share/Web` on QNAP, `~/Sites` on macOS), `pyvenv` (`.dep/.venv/bin/activate`), and macOS shortcuts (`flushdns`, `showfiles`, `hidefiles`, `brewup`).
- Integrated via `./scripter -q aliases` and `./scripter -m aliases`.

### Fix `os_is_macos: command not found` on QNAP (`.core/aliases.sh`)
- Changed `.core/aliases.sh` to check `declare -F os_is_macos` before sourcing `.core/os_detect.sh`, ensuring OS helper functions are always loaded even when `OS_TYPE` is already exported.

### Default `Enter` = `0` in Menus & Standalone Cleanup
- Added `ui_read_menu_choice` in `.core/ui.sh` (`Choice [0]: `) so empty `Enter` input defaults to `0` across `scripter`, `.core/aliases.sh`, `qnapmaster.sh`, and all 7 `modules/common/*` modules.
- Audited and removed legacy `macscripts/` and `unixscripts/` reference directories after passing full quarantine smoke-tests (`shellscript-master` runs 100% standalone).

### QNAP Target Profile Selector & Legacy Alias Support (`.core/aliases.sh`)
- Added `alias_select_profile` and `alias_scan_all_qnap` for QNAP (`/share/homes/<user>/.profile`, `/root/.profile`, `/root/.bashrc`, `/etc/profile`, `/opt/etc/profile`).
- Updated `_alias_read_list` to include standalone legacy `alias ` lines and `_alias_write_list` to handle `sudo` + `.bak` backups + `[VOLATILE RAM]` warnings.

### QNAP Persistence Scanner Alignment (`modules/qnap/qnapmaster.sh`)
- Aligned `qnap_persistence_scan` and `_qnap_file_actions` with `Enter = 0` (`ui_read_menu_choice`) and added `scriptmaster` / `# >>> scripter >>>` cleanup support.

### QNAP `/share/Public/.bash_aliases`, Direct Module Aliases & Legacy Migration
- Added `/share/Public/.bash_aliases` `[PERSISTENT — Centraal Alias Bestand]` to `.core/aliases.sh`, `qnapmaster.sh`, and `# >>> scripter-hook >>>` in `.core/persist.sh`.
- Added `Directe Module-Aliassen` preset (`gitmaster`, `dockermaster`, `dbmaster`, etc.) for QNAP and macOS, updated QNAP Webserver defaults to `/share/Web/`, `/share/Web/DEV/`, `/share/Web/TEST/`, and added `alias_migrate_unixscripts` to migrate legacy `/share/Public/unixscripts` aliases while preserving custom Python/Web rules.

### `AGENTS.md` Architecture & QNAP Standards Update
- Documented functional menu grouping, dynamic numbering, shortcodes (`-x`), `Enter = 0` (`ui_read_menu_choice`), `ui_run_safe`, and QNAP/BusyBox compatibility & persistence rules in `AGENTS.md`.

### QNAP Python 3 Auto-Detection & Alias Preset (`.core/os_detect.sh`, `.core/aliases.sh`)
- Added `os_detect_qnap_python()` in `.core/os_detect.sh` to automatically prepend `.samba_python3`, QPKG Python3, or `/opt/bin` to `PATH` on QNAP.
- Updated `Python Venv Preset` and `alias_add_custom` in `.core/aliases.sh` to configure `export PATH` alongside `alias python3` on QNAP.

### `gitmaster` & `ui_run_safe` Cross-Platform Hardening
- Updated `ui_run_safe` in `.core/ui.sh` to capture and display `stderr` details on command failure.
- Fixed trailing conditional one-liners in `modules/common/git/gitmaster.sh` (`opt_config`, `opt_revert_commit`, `opt_untrack`, `opt_delete_branch`) so skipping optional inputs returns `0` cleanly.

### `macmaster` & macOS Alias Manager Parity
- Upgraded `modules/macos/macsystem/macmanager.sh` to `.core/ui.sh` (`ui_clear_screen`, `ui_read_menu_choice` with `Enter = 0`, `ui_run_safe`, `0) Terug` instead of `X) Exit`), plus `7) Alias Manager` and `--help`.
- Added macOS Target Profile Selector (`~/.zshrc`, `~/.zprofile`, `~/.bash_profile`, `~/.bashrc`, scan all) and `alias_cleanup_legacy_macos` in `.core/aliases.sh`, plus `ui_read_path` in `.core/ui.sh`.

### `gitmaster` Local & Remote Branch Checkout (`modules/common/git/gitmaster.sh`)
- Updated `opt_checkout` to run `git fetch --all --prune`, deduplicate local & `origin/*` branches with `[LOKAAL]` / `[REMOTE - origin]` tags, and support `Enter = 0` (`ui_read_menu_choice`).
- Added Option 24 `opt_merge_to_main` (`merge-main`): pre-flight dirty-tree stash check, merge `--no-ff` into `main`/`master` with optional `origin/main` push, conflict abort guard, and safe `git branch -d` / `origin` cleanup.

### System-Wide UI & Navigation Audit (`.core/deps.sh`, `scripter`, `modules/`)
- Upgraded `deps_menu` (`D) Dependency Center`) in `.core/deps.sh` to `.core/ui.sh` (`ui_clear_screen`, `ui_header`, `ui_item`, `ui_read_menu_choice` with `Enter = 0`, `ui_run_safe`, `0) Terug`).
- Verified `bash -n`, `python3 -m py_compile`, `./scripter --all --help`, `OS_TYPE=QNAP ./scripter --help`, and `Enter = 0` across `P`, `D`, `H`, and all hub-managed modules.
- Standardized `0) Terug` and `Enter = 0` across `cybermaster`, `audiomaster`, `videomaster`, `imagemaster`, `karaokemaster`, and `VIDEO/video-master.sh` (zero `X)`/`q)`/`b)` exit options remaining).
