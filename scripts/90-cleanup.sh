#!/usr/bin/env bash
# Removes everything this demo created, in a safe order.
# It KEEPS shared, cluster-level items that other workloads may depend on:
#   - the Service Mesh 3 Operator and the Kiali Operator
#   - the IstioCNI resource "default" and the istio-cni namespace
#   - the user-workload monitoring setting
# The guide (section "Cleanup") explains how to remove those too on a throw-away cluster.
#
# Usage:  bash scripts/90-cleanup.sh --yes

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"

if [ "${1:-}" != "--yes" ]; then
  echo "This deletes the namespaces ${APP_NS}, ${OUT_NS} and ${CP_NS}, the Istio resource"
  echo "'${MESH_NAME}', the Kiali instance '${KIALI_NAME}' and one ClusterRoleBinding."
  echo "Re-run with --yes to confirm:  bash scripts/90-cleanup.sh --yes"
  exit 1
fi
require_oc

# delete_demo_ns <namespace>: deletes a namespace only if this demo created it.
delete_demo_ns() {
  local ns="$1"
  if ! ns_exists "${ns}"; then
    echo "Namespace '${ns}' does not exist. Skipping."
    return 0
  fi
  if [ "$(oc get namespace "${ns}" -o jsonpath='{.metadata.labels.app\.kubernetes\.io/part-of}' 2>/dev/null)" != "partner-mesh-demo" ]; then
    echo "REFUSED: namespace '${ns}' does not carry the label ${DEMO_LABEL}, so this script did not create it. Not deleting."
    return 1
  fi
  oc delete namespace "${ns}" --wait=true --timeout=300s
}

FAILED=0

echo "1/5 Removing the Kiali instance (while the Kiali Operator is still running, so it can clean up after itself)"
if crd_exists kialis.kiali.io && ns_exists "${CP_NS}"; then
  oc delete kialis.kiali.io "${KIALI_NAME}" -n "${CP_NS}" --ignore-not-found --wait=true --timeout=300s
fi
oc delete clusterrolebinding partner-kiali-monitoring-rbac --ignore-not-found

echo "2/5 Removing the outside clients"
delete_demo_ns "${OUT_NS}" || FAILED=1

echo "3/5 Removing the application, gateway, route and all mesh configuration"
delete_demo_ns "${APP_NS}" || FAILED=1

echo "4/5 Removing the Istio control plane '${MESH_NAME}'"
if crd_exists istios.sailoperator.io; then
  oc delete istios.sailoperator.io "${MESH_NAME}" --ignore-not-found --wait=true --timeout=300s
fi

echo "5/5 Removing the control-plane namespace"
delete_demo_ns "${CP_NS}" || FAILED=1

echo
if [ "${FAILED}" -ne 0 ]; then
  echo "Cleanup finished WITH PROBLEMS. Read the messages above; at least one namespace was not deleted."
else
  echo "Cleanup finished. Kept on purpose: Operators, IstioCNI 'default', monitoring configuration."
fi
echo "Verification (each command should print nothing):"
echo "  oc get namespaces -l ${DEMO_LABEL} -o name"
echo "  oc get istios.sailoperator.io ${MESH_NAME} -o name --ignore-not-found"
exit "${FAILED}"
