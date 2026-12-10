#!/usr/bin/env bash
set -euo pipefail

# Start/kill helper for whatever stage is currently in active/. Use
# apply-config.sh to pick/switch stages - this script just deploys or
# destroys the topology already applied.

C='\033[0;36m'
Y='\033[1;33m'
G='\033[0;32m'
R='\033[0;31m'
N='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTIVE_DIR="${SCRIPT_DIR}/active"
CLAB="${CLAB:-containerlab}"   # override if `sudo containerlab` needs an exact resolved path (see README-nixos.md)

usage() {
    printf "Usage: %s {start|kill|status}\n\n" "$0"
    printf "  start   containerlab deploy on the active topology\n"
    printf "  kill    containerlab destroy on the active topology\n"
    printf "  status  containerlab inspect on the active topology\n"
    exit 1
}

[[ $# -eq 1 ]] || usage

if ! compgen -G "${ACTIVE_DIR}/*.clab.yml" > /dev/null; then
    printf "${R}No active stage in %s — run ./apply-config.sh first${N}\n" "$ACTIVE_DIR"
    exit 1
fi

topo_file="$(basename "$(ls "${ACTIVE_DIR}"/*.clab.yml | head -1)")"

case "$1" in
    start)
        printf "${G}==> deploying $(cat "${ACTIVE_DIR}/.current-stage" 2>/dev/null || echo active stage)${N}\n"
        (cd "$ACTIVE_DIR" && sudo "$CLAB" deploy -t "$topo_file")
        ;;

    kill)
        printf "${R}This will destroy all containers for the active topology${N}\n"
        printf "${Y}Are you sure? (y/N): ${N}"
        read -r confirm
        if [[ "${confirm,,}" != "y" ]]; then
            printf "Aborted.\n"
            exit 0
        fi
        printf "${G}==> destroying $(cat "${ACTIVE_DIR}/.current-stage" 2>/dev/null || echo active stage)${N}\n"
        (cd "$ACTIVE_DIR" && sudo "$CLAB" destroy -t "$topo_file")
        ;;

    status)
        (cd "$ACTIVE_DIR" && sudo "$CLAB" inspect -t "$topo_file")
        ;;

    *)
        usage
        ;;
esac
