#!/usr/bin/env bash

set -o pipefail

VERSION="1.0.0"

# Colors (disabled when output is not a terminal or NO_COLOR is set)
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    RESET=$'\033[0m'
    BOLD=$'\033[1m'
    DIM=$'\033[2m'
    RED=$'\033[31m'
    GREEN=$'\033[32m'
    YELLOW=$'\033[33m'
    BLUE=$'\033[34m'
    CYAN=$'\033[36m'
    WHITE=$'\033[97m'
    MAGENTA=$'\033[35m'
    CHECK="${GREEN}✔${RESET}"
    CROSS="${RED}✘${RESET}"
    ARROW="${CYAN}➜${RESET}"
else
    RESET=''
    BOLD=''
    DIM=''
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    CYAN=''
    WHITE=''
    MAGENTA=''
    CHECK='✔'
    CROSS='✘'
    ARROW='➜'
fi

declare -a REPO_NAMES=()
declare -a REPO_VIS=()
declare -a SELECTED_IDS=()

ACTION=""
SELECTOR=""
SELECT_ALL=0
PRIVACY=""
ASSUME_YES=0
USERNAME=""
SELECTOR_ERROR=""

usage() {
    cat <<EOF
GitHub Repository Manager v${VERSION}

Delete GitHub repositories, change their visibility, and manage GitHub CLI
authentication.

USAGE
  grm [OPTIONS]
  ./deleteRepo.sh [OPTIONS]

ACTIONS
  -l, --list                    List repositories with IDs and visibility
  -d, --delete                  Delete selected repositories
  -p, --privacy <public|private>
                                Change selected repositories' visibility
      --logout                  Log out of the GitHub CLI (local credentials)

SELECTION
  -i, --id <selector>           Select repositories by ID: 1, 1,3,5, 2-4, or all
      --select-all              Select all repositories (same as --id all)

OPTIONS
  -y, --yes                     Skip confirmation prompts (required in
                                non-interactive mode)
  -h, --help                    Show this help message
  -v, --version                 Show version (v${VERSION})

EXAMPLES
  grm --list
  grm --id 1,3-5 --delete
  grm --select-all --delete --yes
  grm --id 2 --privacy private
  grm --logout
  grm --version
  grm
EOF
}

set_action() {
    if [[ -n "$ACTION" ]]; then
        echo "Error: Only one action can be specified at a time." >&2
        exit 2
    fi
    ACTION="$1"
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -v|--version)
                echo "GitHub Repository Manager v${VERSION}"
                exit 0
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            -l|--list)
                set_action "list"
                shift
                ;;
            -d|--delete)
                set_action "delete"
                shift
                ;;
            -p|--privacy)
                if [[ $# -lt 2 ]]; then
                    echo "Error: --privacy requires a value (public or private)." >&2
                    exit 2
                fi
                PRIVACY="${2,,}"
                if [[ "$PRIVACY" != "public" && "$PRIVACY" != "private" ]]; then
                    echo "Error: Invalid visibility '$2'. Use 'public' or 'private'." >&2
                    exit 2
                fi
                set_action "privacy"
                shift 2
                ;;
            --privacy=*)
                PRIVACY="${1#*=}"
                PRIVACY="${PRIVACY,,}"
                if [[ "$PRIVACY" != "public" && "$PRIVACY" != "private" ]]; then
                    echo "Error: Invalid visibility '${1#*=}'. Use 'public' or 'private'." >&2
                    exit 2
                fi
                set_action "privacy"
                shift
                ;;
            -i|--id)
                if [[ $# -lt 2 ]]; then
                    echo "Error: --id requires a selector (e.g. 1, 1,3,5, 2-4, or all)." >&2
                    exit 2
                fi
                SELECTOR="$2"
                shift 2
                ;;
            --id=*)
                SELECTOR="${1#*=}"
                shift
                ;;
            --select-all)
                SELECT_ALL=1
                shift
                ;;
            -y|--yes)
                ASSUME_YES=1
                shift
                ;;
            --logout)
                set_action "logout"
                shift
                ;;
            --)
                shift
                if [[ $# -gt 0 ]]; then
                    echo "Error: Unexpected argument '$1'." >&2
                    exit 2
                fi
                ;;
            -*)
                echo "Error: Unknown option '$1'. Run with --help for usage." >&2
                exit 2
                ;;
            *)
                echo "Error: Unexpected argument '$1'. Run with --help for usage." >&2
                exit 2
                ;;
        esac
    done

    if (( SELECT_ALL == 1 )); then
        if [[ -n "$SELECTOR" ]]; then
            echo "Error: Use either --id or --select-all, not both." >&2
            exit 2
        fi
        SELECTOR="all"
    fi

    if [[ -z "$ACTION" && -n "$SELECTOR" ]]; then
        echo "Error: --id/--select-all require an action (--delete or --privacy)." >&2
        exit 2
    fi

    if [[ "$ACTION" == "delete" || "$ACTION" == "privacy" ]]; then
        if [[ -z "$SELECTOR" ]]; then
            echo "Error: --${ACTION} requires --id <selector> or --select-all." >&2
            exit 2
        fi
    fi
}

check_gh() {
    if ! command -v gh >/dev/null 2>&1; then
        echo "Error: GitHub CLI (gh) is not installed. Install it from https://cli.github.com/" >&2
        exit 1
    fi
}

authenticate() {
    if ! USERNAME=$(gh api user --jq '.login' 2>/dev/null) || [[ -z "$USERNAME" ]]; then
        echo "Error: GitHub authentication failed." >&2
        echo "Run 'gh auth login' and 'gh auth refresh -s delete_repo' first." >&2
        exit 1
    fi
}

fetch_repos() {
    REPO_NAMES=()
    REPO_VIS=()

    local output
    if ! output=$(gh repo list "$USERNAME" --limit 1000 \
        --json nameWithOwner,isPrivate \
        --jq '.[] | [.nameWithOwner, (if .isPrivate then "private" else "public" end)] | @tsv' 2>/dev/null); then
        return 1
    fi

    local name vis
    while IFS=$'\t' read -r name vis; do
        [[ -z "$name" ]] && continue
        REPO_NAMES+=("$name")
        REPO_VIS+=("$vis")
    done <<< "$output"

    return 0
}

print_repo_list() {
    local total=${#REPO_NAMES[@]}
    local i id
    echo -e "  ${BLUE}${BOLD}Repositories found:${RESET} ${WHITE}${total}${RESET}"
    echo -e "  ${DIM}────  ──────────────────────────────────────────────  ──────────${RESET}"
    echo -e "  ${BOLD}#     REPOSITORY                                          VISIBILITY${RESET}"
    for ((i=0; i<total; i++)); do
        id=$((i+1))
        printf "  %-4s  %-50s  %s\n" "$id" "${REPO_NAMES[$i]}" "${REPO_VIS[$i]}"
    done
    echo -e "  ${DIM}────  ──────────────────────────────────────────────  ──────────${RESET}"
}

parse_selector() {
    local spec="$1"
    local total="$2"
    local -a seen=()
    local normalized i part start end id

    SELECTED_IDS=()
    SELECTOR_ERROR=""

    if (( total <= 0 )); then
        SELECTOR_ERROR="No repositories available."
        return 1
    fi

    # Remove all whitespace for forgiving parsing
    spec="${spec//[[:space:]]/}"
    if [[ -z "$spec" ]]; then
        SELECTOR_ERROR="Selection cannot be empty."
        return 1
    fi

    normalized="${spec,,}"
    if [[ "$normalized" == "all" ]]; then
        for ((i=1; i<=total; i++)); do
            SELECTED_IDS+=("$i")
        done
        return 0
    fi

    for ((i=1; i<=total; i++)); do
        seen[$i]=0
    done

    local -a parts=()
    IFS=',' read -ra parts <<< "$spec"

    for part in "${parts[@]}"; do
        if [[ -z "$part" ]]; then
            SELECTOR_ERROR="Invalid selection syntax '$1'."
            return 1
        elif [[ "$part" =~ ^([0-9]+)-([0-9]+)$ ]]; then
            start=$((10#${BASH_REMATCH[1]}))
            end=$((10#${BASH_REMATCH[2]}))
            if (( start < 1 || end < 1 || start > total || end > total )); then
                SELECTOR_ERROR="Repository ID out of range (1-${total}) in '$part'."
                return 1
            fi
            if (( start > end )); then
                SELECTOR_ERROR="Invalid range '$part': start must not exceed end."
                return 1
            fi
            for ((id=start; id<=end; id++)); do
                if (( seen[id] == 0 )); then
                    SELECTED_IDS+=("$id")
                    seen[id]=1
                fi
            done
        elif [[ "$part" =~ ^[0-9]+$ ]]; then
            id=$((10#$part))
            if (( id < 1 || id > total )); then
                SELECTOR_ERROR="Repository ID '$part' out of range (1-${total})."
                return 1
            fi
            if (( seen[id] == 0 )); then
                SELECTED_IDS+=("$id")
                seen[id]=1
            fi
        else
            SELECTOR_ERROR="Invalid selection '$part'. Use IDs, ranges, or 'all'."
            return 1
        fi
    done

    if [[ ${#SELECTED_IDS[@]} -eq 0 ]]; then
        SELECTOR_ERROR="No repositories selected."
        return 1
    fi

    return 0
}

print_selected() {
    local idx pos
    for idx in "${SELECTED_IDS[@]}"; do
        pos=$((idx-1))
        echo -e "  ${MAGENTA}${BOLD}#${idx}${RESET} ${WHITE}${REPO_NAMES[$pos]}${RESET} ${DIM}(${REPO_VIS[$pos]})${RESET}"
    done
}

confirm_destructive() {
    local prompt="$1"
    if (( ASSUME_YES == 1 )); then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo -e "  ${CROSS} Refusing to continue without confirmation in non-interactive mode. Use --yes." >&2
        return 2
    fi

    local answer
    read -rp "$prompt" answer || answer=""
    [[ "$answer" =~ ^[Yy]$ ]]
}

confirm_delete_all() {
    local count="$1"
    if (( ASSUME_YES == 1 )); then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo -e "  ${CROSS} Refusing to delete all repositories without confirmation in non-interactive mode. Use --yes." >&2
        return 2
    fi

    echo -e "  ${RED}${BOLD}WARNING:${RESET} You are about to permanently delete ${BOLD}all ${count} repositories${RESET}."
    local answer
    read -rp "$(echo -e "  ${ARROW} Type ${BOLD}DELETE ALL${RESET} to confirm: ")" answer || answer=""
    [[ "$answer" == "DELETE ALL" ]]
}

print_summary() {
    local primary_label="$1"
    local primary="$2"
    local skipped="$3"
    local failed="$4"

    echo
    echo -e "${CYAN}${BOLD}"
    echo "  ╔══════════════════════════════════════════╗"
    echo "  ║                 SUMMARY                  ║"
    echo "  ╚══════════════════════════════════════════╝"
    echo -e "${RESET}"
    echo -e "  ${GREEN}✔ ${primary_label}:${RESET}  ${primary}"
    echo -e "  ${YELLOW}➜ Skipped:${RESET}  ${skipped}"
    echo -e "  ${RED}✘ Failed:${RESET}   ${failed}"
    echo
}

process_delete() {
    local total=${#REPO_NAMES[@]}
    local count=${#SELECTED_IDS[@]}
    local is_all=0
    local rc=0
    local idx pos repo deleted=0 failed=0

    echo
    echo -e "  ${BLUE}${BOLD}Selected repositories:${RESET}"
    print_selected
    echo

    if (( total > 1 && count == total )); then
        is_all=1
    fi

    if (( is_all == 1 )); then
        confirm_delete_all "$count"
        rc=$?
    else
        confirm_destructive "$(echo -e "  ${ARROW} Delete ${BOLD}${count}${RESET} selected repositories? [y/N]: ")"
        rc=$?
    fi

    if (( rc == 2 )); then
        return 1
    fi
    if (( rc != 0 )); then
        echo -e "  ${YELLOW}Deletion cancelled.${RESET}"
        return 0
    fi

    for idx in "${SELECTED_IDS[@]}"; do
        pos=$((idx-1))
        repo="${REPO_NAMES[$pos]}"
        echo -e "  ${ARROW} Deleting ${BOLD}${repo}${RESET}..."
        if gh repo delete "$repo" --yes; then
            deleted=$((deleted + 1))
            echo -e "  ${CHECK} ${GREEN}Repository deleted.${RESET}"
        else
            failed=$((failed + 1))
            echo -e "  ${CROSS} ${RED}Deletion failed.${RESET}"
        fi
    done

    print_summary "Deleted" "$deleted" 0 "$failed"
    if (( failed > 0 )); then
        return 1
    fi
    return 0
}

process_privacy() {
    local visibility="$1"
    local count=${#SELECTED_IDS[@]}
    local rc=0
    local idx pos repo current changed=0 skipped=0 failed=0

    echo
    echo -e "  ${BLUE}${BOLD}Selected repositories:${RESET}"
    print_selected
    echo

    confirm_destructive "$(echo -e "  ${ARROW} Change visibility of ${BOLD}${count}${RESET} selected repositories to ${BOLD}${visibility}${RESET}? [y/N]: ")"
    rc=$?
    if (( rc == 2 )); then
        return 1
    fi
    if (( rc != 0 )); then
        echo -e "  ${YELLOW}Visibility change cancelled.${RESET}"
        return 0
    fi

    for idx in "${SELECTED_IDS[@]}"; do
        pos=$((idx-1))
        repo="${REPO_NAMES[$pos]}"
        current="${REPO_VIS[$pos]}"

        if [[ "$current" == "$visibility" ]]; then
            skipped=$((skipped + 1))
            echo -e "  ${DIM}${repo} is already ${visibility}; skipped.${RESET}"
            continue
        fi

        echo -e "  ${ARROW} Changing ${BOLD}${repo}${RESET}: ${current} -> ${visibility}..."
        if gh repo edit "$repo" --visibility "$visibility" --accept-visibility-change-consequences; then
            changed=$((changed + 1))
            echo -e "  ${CHECK} ${GREEN}Visibility updated.${RESET}"
        else
            failed=$((failed + 1))
            echo -e "  ${CROSS} ${RED}Failed to update visibility.${RESET}"
        fi
    done

    print_summary "Changed" "$changed" "$skipped" "$failed"
    if (( failed > 0 )); then
        return 1
    fi
    return 0
}

perform_logout() {
    local user="$1"
    local rc=0

    confirm_destructive "$(echo -e "  ${ARROW} Log out of GitHub CLI (${BOLD}${user:-current account}${RESET})? [y/N]: ")"
    rc=$?
    if (( rc == 2 )); then
        return 1
    fi
    if (( rc != 0 )); then
        echo -e "  ${YELLOW}Logout cancelled.${RESET}"
        return 2
    fi

    local -a cmd=(gh auth logout --hostname github.com)
    if [[ -n "$user" ]]; then
        cmd+=(--user "$user")
    fi

    if "${cmd[@]}"; then
        echo -e "  ${CHECK} ${GREEN}Logged out of GitHub CLI.${RESET}"
        echo -e "  ${DIM}Local credentials were removed; tokens were not revoked.${RESET}"
        return 0
    else
        echo -e "  ${CROSS} ${RED}Logout failed.${RESET}" >&2
        return 1
    fi
}

show_banner() {
    echo -e "${CYAN}${BOLD}"
    echo "  ╔══════════════════════════════════════════╗"
    echo "  ║          GITHUB REPOSITORY MANAGER       ║"
    echo "  ║              by jahin-ahnaf              ║"
    echo "  ║                  v${VERSION}                  ║"
    echo "  ╚══════════════════════════════════════════╝"
    echo -e "${RESET}"
}

run_interactive() {
    if [[ ! -t 0 ]]; then
        echo "Error: No interactive terminal detected. Specify an action with flags (see --help)." >&2
        exit 2
    fi

    check_gh

    if [[ -t 1 ]]; then
        clear
    fi

    show_banner
    echo -e "${DIM}  Fetching authenticated GitHub account...${RESET}"
    authenticate
    echo -e "  ${CHECK} Logged in as ${BOLD}${WHITE}${USERNAME}${RESET}"

    if ! fetch_repos; then
        echo -e "  ${CROSS} Failed to fetch repositories." >&2
        exit 1
    fi

    local choice selector visibility_input visibility rc
    while true; do
        echo
        if [[ ${#REPO_NAMES[@]} -eq 0 ]]; then
            echo -e "  ${YELLOW}No repositories found.${RESET}"
        else
            print_repo_list
        fi

        echo
        echo -e "  ${CYAN}${BOLD}Actions${RESET}"
        echo "    1) Delete repositories"
        echo "    2) Change repository visibility"
        echo "    3) Log out"
        echo "    4) Refresh repository list"
        echo "    5) Quit"
        echo

        if ! read -rp "$(echo -e "  ${ARROW} Select an option: ")" choice; then
            echo
            exit 0
        fi

        case "$choice" in
            1)
                if [[ ${#REPO_NAMES[@]} -eq 0 ]]; then
                    echo -e "  ${YELLOW}No repositories available to delete.${RESET}"
                    continue
                fi
                read -rp "$(echo -e "  ${ARROW} Repository IDs (e.g. 1, 1,3-5, all): ")" selector || continue
                if ! parse_selector "$selector" "${#REPO_NAMES[@]}"; then
                    echo -e "  ${CROSS} ${RED}${SELECTOR_ERROR}${RESET}" >&2
                    continue
                fi
                process_delete
                if ! fetch_repos; then
                    echo -e "  ${CROSS} Failed to refresh repositories." >&2
                fi
                ;;
            2)
                if [[ ${#REPO_NAMES[@]} -eq 0 ]]; then
                    echo -e "  ${YELLOW}No repositories available to update.${RESET}"
                    continue
                fi
                read -rp "$(echo -e "  ${ARROW} Repository IDs (e.g. 1, 1,3-5, all): ")" selector || continue
                if ! parse_selector "$selector" "${#REPO_NAMES[@]}"; then
                    echo -e "  ${CROSS} ${RED}${SELECTOR_ERROR}${RESET}" >&2
                    continue
                fi
                read -rp "$(echo -e "  ${ARROW} New visibility (${GREEN}public${RESET}/${YELLOW}private${RESET}): ")" visibility_input || continue
                visibility="${visibility_input,,}"
                if [[ "$visibility" != "public" && "$visibility" != "private" ]]; then
                    echo -e "  ${CROSS} ${RED}Invalid visibility. Use 'public' or 'private'.${RESET}" >&2
                    continue
                fi
                process_privacy "$visibility"
                if ! fetch_repos; then
                    echo -e "  ${CROSS} Failed to refresh repositories." >&2
                fi
                ;;
            3)
                perform_logout "$USERNAME"
                rc=$?
                if (( rc == 0 )); then
                    exit 0
                fi
                ;;
            4)
                if fetch_repos; then
                    echo -e "  ${CHECK} Repository list refreshed."
                else
                    echo -e "  ${CROSS} ${RED}Failed to fetch repositories.${RESET}" >&2
                fi
                ;;
            5|q|Q)
                echo -e "  ${DIM}Goodbye.${RESET}"
                exit 0
                ;;
            *)
                echo -e "  ${YELLOW}Invalid option. Choose 1-5.${RESET}"
                ;;
        esac
    done
}

parse_args "$@"

if [[ -z "$ACTION" ]]; then
    run_interactive
fi

check_gh

case "$ACTION" in
    list)
        authenticate
        if ! fetch_repos; then
            echo "Error: Failed to fetch repositories." >&2
            exit 1
        fi
        if [[ ${#REPO_NAMES[@]} -eq 0 ]]; then
            echo "No repositories found."
            exit 0
        fi
        print_repo_list
        exit 0
        ;;
    delete|privacy)
        authenticate
        if ! fetch_repos; then
            echo "Error: Failed to fetch repositories." >&2
            exit 1
        fi
        if [[ ${#REPO_NAMES[@]} -eq 0 ]]; then
            echo "Error: No repositories found." >&2
            exit 1
        fi
        if ! parse_selector "$SELECTOR" "${#REPO_NAMES[@]}"; then
            echo "Error: ${SELECTOR_ERROR}" >&2
            exit 2
        fi
        if [[ "$ACTION" == "delete" ]]; then
            process_delete
            exit $?
        else
            process_privacy "$PRIVACY"
            exit $?
        fi
        ;;
    logout)
        logout_user=$(gh api user --jq '.login' 2>/dev/null || true)
        perform_logout "$logout_user"
        rc=$?
        if (( rc == 2 )); then
            exit 0
        fi
        exit "$rc"
        ;;
esac
