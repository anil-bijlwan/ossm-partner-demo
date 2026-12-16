#!/usr/bin/env bash
# Shared helpers for the demo scripts. Sourced by the other scripts, not run directly.
# shellcheck disable=SC2034  # the variables below are used by the scripts that source this file

MESH_NAME="partner-mesh"
CP_NS="partner-mesh-system"
APP_NS="partner-bookinfo"
OUT_NS="partner-mesh-outside"
KIALI_NAME="partner-kiali"
GATEWAY_NAME="partner-ingressgateway"
ROUTE_NAME="partner-bookinfo"
DEMO_LABEL="app.kubernetes.io/part-of=partner-mesh-demo"

PASS_COUNT=0
WARN_COUNT=0
STOP_COUNT=0

pass() { PASS_COUNT=$((PASS_COUNT + 1)); printf 'PASS  %s\n' "$*"; }
warn() { WARN_COUNT=$((WARN_COUNT + 1)); printf 'WARN  %s\n' "$*"; }
stop() { STOP_COUNT=$((STOP_COUNT + 1)); printf 'STOP  %s\n' "$*"; }
info() { printf 'INFO  %s\n' "$*"; }
section() { printf '\n== %s ==\n' "$*"; }

require_oc() {
  if ! command -v oc >/dev/null 2>&1; then
    echo "STOP  The 'oc' command was not found. Use the lab terminal or install the OpenShift CLI." >&2
    exit 1
  fi
  if ! oc whoami >/dev/null 2>&1; then
    echo "STOP  You are not logged in. Run 'oc login' with the cluster-admin credentials from the lab." >&2
    exit 1
  fi
}

# crd_exists <crd-name>: true if the cluster knows this custom resource type.
crd_exists() { oc get crd "$1" >/dev/null 2>&1; }

# ns_exists <namespace>
ns_exists() { oc get namespace "$1" >/dev/null 2>&1; }

summary() {
  printf '\n== Summary ==\n%s PASS, %s WARN, %s STOP\n' "$PASS_COUNT" "$WARN_COUNT" "$STOP_COUNT"
}
