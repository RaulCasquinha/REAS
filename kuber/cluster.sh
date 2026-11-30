#!/usr/bin/env bash
set -euo pipefail

# Quick start/kill helper for the minikube cluster AND the Online Boutique
# app used by run-lab.sh / servicemesh. start brings up the cluster and
# deploys the app; kill tears both down at once (minikube delete wipes
# everything running on the cluster). Use servicemesh/cluster.sh to
# start/kill just the Istio layer on top of this.

C='\033[0;36m'
Y='\033[1;33m'
G='\033[0;32m'
R='\033[0;31m'
N='\033[0m'

DEMO_DIR="$(dirname "$0")/microservices-demo"

usage() {
    printf "Usage: %s {start|kill|status}\n\n" "$0"
    printf "  start   start minikube and deploy Online Boutique\n"
    printf "  kill    tear down the cluster and app completely (minikube delete)\n"
    printf "  status  show whether the cluster is up and list nodes/pods\n"
    exit 1
}

[[ $# -eq 1 ]] || usage

case "$1" in
    start)
        printf "${G}==> starting minikube${N}\n"
        minikube start --driver=docker --cpus=4 --memory=8192
        kubectl cluster-info
        kubectl get nodes

        printf "${G}==> deploying Online Boutique${N}\n"
        if [[ ! -d "$DEMO_DIR" ]]; then
            git clone --depth 1 --branch v0 https://github.com/GoogleCloudPlatform/microservices-demo.git "$DEMO_DIR"
        else
            printf "${Y}    ↳ microservices-demo already cloned, skipping git clone${N}\n"
        fi
        kubectl apply -f "${DEMO_DIR}/release/kubernetes-manifests.yaml"
        printf "${Y}    ↳ waiting for pods to be scheduled...${N}\n"
        until [[ "$(kubectl get pods --no-headers 2>/dev/null | wc -l)" -gt 0 ]]; do sleep 2; done
        kubectl wait --for=condition=ready pod --all --timeout=300s
        kubectl get pods
        ;;

    kill)
        printf "${R}This will delete the minikube cluster and everything running on it${N}\n"
        printf "${Y}Are you sure? (y/N): ${N}"
        read -r confirm
        if [[ "${confirm,,}" != "y" ]]; then
            printf "Aborted.\n"
            exit 0
        fi
        printf "${G}==> deleting minikube cluster${N}\n"
        minikube delete
        ;;

    status)
        if minikube status &>/dev/null; then
            printf "${G}==> cluster is up${N}\n"
            minikube status
            kubectl get nodes
            kubectl get pods -A
        else
            printf "${R}==> cluster is not running${N}\n"
        fi
        ;;

    *)
        usage
        ;;
esac
