
#!/usr/bin/env bash

set -o pipefail

# Colors
RESET='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'
RED='\033[31m'
GREEN='\033[32m'
YELLOW='\033[33m'
BLUE='\033[34m'
CYAN='\033[36m'
WHITE='\033[97m'
MAGENTA='\033[35m'

# Symbols
CHECK="${GREEN}✔${RESET}"
CROSS="${RED}✘${RESET}"
ARROW="${CYAN}➜${RESET}"

clear

# Header
echo -e "${CYAN}${BOLD}"
echo "  ╔══════════════════════════════════════════╗"
echo "  ║          GITHUB REPOSITORY MANAGER       ║"
echo "  ║              by jahin-ahnaf              ║"
echo "  ╚══════════════════════════════════════════╝"
echo -e "${RESET}"

# Authentication
echo -e "${DIM}  Fetching authenticated GitHub account...${RESET}"

username=$(gh api user --jq '.login') || {
    echo -e "  ${CROSS} Authentication failed."
    exit 1
}

echo -e "  ${CHECK} Logged in as ${BOLD}${WHITE}$username${RESET}"

# Fetch repositories
mapfile -t repos < <(
    gh repo list "$username" --limit 1000 \
        --json nameWithOwner \
        --jq '.[].nameWithOwner'
)

if [[ ${#repos[@]} -eq 0 ]]; then
    echo -e "\n  ${YELLOW}No repositories found.${RESET}"
    exit 1
fi

total=${#repos[@]}
deleted=0
skipped=0
failed=0

echo
echo -e "  ${BLUE}${BOLD}Repositories found:${RESET} ${WHITE}$total${RESET}"
echo -e "  ${DIM}────────────────────────────────────────────${RESET}"

# Repository loop
for ((i=0; i<total; i++)); do
    repo="${repos[$i]}"
    current=$((i+1))

    echo
    echo -e "  ${MAGENTA}${BOLD}[$current/$total]${RESET} ${WHITE}${BOLD}$repo${RESET}"

    read -rp "$(echo -e "  ${ARROW} Delete this repository? ${GREEN}[y]${RESET} ${RED}[n]${RESET} ${YELLOW}[q]${RESET}: ")" answer

    case "$answer" in
        y|Y)
            if gh repo delete "$repo" --yes; then
                ((deleted++))
                echo -e "  ${CHECK} ${GREEN}Repository deleted.${RESET}"
            else
                ((failed++))
                echo -e "  ${CROSS} ${RED}Deletion failed.${RESET}"
            fi
            ;;
        q|Q)
            echo -e "\n  ${YELLOW}Operation cancelled by user.${RESET}"
            break
            ;;
        *)
            ((skipped++))
            echo -e "  ${DIM}Skipped.${RESET}"
            ;;
    esac

    echo -e "  ${DIM}────────────────────────────────────────────${RESET}"
done

# Summary
echo
echo -e "${CYAN}${BOLD}"
echo "  ╔══════════════════════════════════════════╗"
echo "  ║                 SUMMARY                  ║"
echo "  ╚══════════════════════════════════════════╝"
echo -e "${RESET}"

echo -e "  ${GREEN}✔ Deleted:${RESET}  $deleted"
echo -e "  ${YELLOW}➜ Skipped:${RESET}  $skipped"
echo -e "  ${RED}✘ Failed:${RESET}   $failed"
echo
echo -e "  ${DIM}GitHub Repository Manager | $username${RESET}"
echo
