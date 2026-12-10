#!/usr/bin/env bash
set -euo pipefail

# Lets you pick one of the Containerlab stages in this folder (each stage is a
# subfolder containing its own *.clab.yml topology and configs/) and copies it
# into ./active/, destroying whatever topology is currently running there
# first, then deploys the new one.
#
# Stages so far:
#   01-anycast/multicast-intra        -> anycast.clab.yml
#   02-multicast-intra/*.clab.yml
#   03-multicast-inter/*.clab.yml
#
# "active", "images" and "apply-config.sh" itself are never listed as stages.

C='\033[0;36m'
Y='\033[1;33m'
G='\033[0;32m'
R='\033[0;31m'
N='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTIVE_DIR="${SCRIPT_DIR}/active"
CLAB="${CLAB:-containerlab}"   # override if `sudo containerlab` needs an exact resolved path (see README-nixos.md)

# ── discover available stages ──────────────────────────────────────────────
stages=()
for dir in "$SCRIPT_DIR"/*/; do
    name="$(basename "$dir")"
    [[ "$name" == "active" || "$name" == "images" ]] && continue
    if compgen -G "${dir}*.clab.yml" > /dev/null; then
        stages+=("$name")
    fi
done

if [[ ${#stages[@]} -eq 0 ]]; then
    printf "${R}No stages found under %s${N}\n" "$SCRIPT_DIR"
    printf "Add a subfolder with its own *.clab.yml topology first.\n"
    exit 1
fi

# ── show current state ──────────────────────────────────────────────────────
if [[ -f "${ACTIVE_DIR}/.current-stage" ]]; then
    current="$(cat "${ACTIVE_DIR}/.current-stage")"
    printf "${Y}Currently active: %s${N}\n\n" "$current"
fi

# ── pick a stage ─────────────────────────────────────────────────────────────
printf "${G}Available stages:${N}\n"
for i in "${!stages[@]}"; do
    printf "  %d) %s\n" "$((i + 1))" "${stages[$i]}"
done
printf "\n${Y}Select a stage [1-%d]: ${N}" "${#stages[@]}"
read -r choice

if ! [[ "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#stages[@]} )); then
    printf "${R}Invalid selection.${N}\n"
    exit 1
fi

selected="${stages[$((choice - 1))]}"
printf "\n${G}==> applying stage: %s${N}\n" "$selected"

# ── tear down whatever is currently running ──────────────────────────────────
if compgen -G "${ACTIVE_DIR}/*.clab.yml" > /dev/null; then
    printf "${G}==> destroying currently active topology${N}\n"
    topo_file="$(ls "${ACTIVE_DIR}"/*.clab.yml | head -1)"
    (cd "$ACTIVE_DIR" && sudo "$CLAB" destroy -t "$(basename "$topo_file")") || true
fi

# ── copy the selected stage into place ────────────────────────────────────────
printf "${G}==> copying %s into %s${N}\n" "$selected" "$ACTIVE_DIR"
rm -rf "$ACTIVE_DIR"
mkdir -p "$ACTIVE_DIR"
cp -r "${SCRIPT_DIR}/${selected}/." "$ACTIVE_DIR/"
echo "$selected" > "${ACTIVE_DIR}/.current-stage"

# ── bring it up ────────────────────────────────────────────────────────────────
topo_file="$(ls "${ACTIVE_DIR}"/*.clab.yml | head -1)"
printf "${G}==> deploying %s${N}\n" "$(basename "$topo_file")"
(cd "$ACTIVE_DIR" && sudo "$CLAB" deploy -t "$(basename "$topo_file")")

printf "\n${G}Done.${N} %s is now running from %s\n" "$selected" "$ACTIVE_DIR"
(cd "$ACTIVE_DIR" && sudo "$CLAB" inspect -t "$(basename "$topo_file")")
