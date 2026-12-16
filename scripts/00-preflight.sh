#!/usr/bin/env bash
# Preflight check for the Service Mesh partner demo.
# READ-ONLY: this script only runs "oc get" and "oc auth can-i". It changes nothing.
#
# Result lines:
#   PASS  the check is fine
#   WARN  read the message; you can continue, usually with a small adjustment
#   STOP  do not continue on this cluster until the condition is resolved
#   INFO  information to write into the acceptance record
#
# Usage:  bash scripts/00-preflight.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"
require_oc

section "1. Login and permissions"
info "User: $(oc whoami)   API: $(oc whoami --show-server 2>/dev/null)"
if [ "$(oc auth can-i '*' '*' --all-namespaces 2>/dev/null)" = "yes" ]; then
  pass "You have cluster-admin rights."
else
  stop "You do not have cluster-admin rights. Installing Operators and cluster-scoped resources needs them."
fi

section "2. OpenShift version"
OCP_VERSION="$(oc get clusterversion version -o jsonpath='{.status.desired.version}' 2>/dev/null)"
if [ -z "${OCP_VERSION}" ]; then
  warn "Could not read the OpenShift version. Check it in the console (Administration > Cluster Settings). 4.20 or later is required."
else
  OCP_MAJOR="${OCP_VERSION%%.*}"
  OCP_REST="${OCP_VERSION#*.}"
  OCP_MINOR="${OCP_REST%%.*}"
  case "${OCP_MAJOR}${OCP_MINOR}" in
    *[!0-9]*) warn "OpenShift version '${OCP_VERSION}' has an unexpected format. 4.20 or later is required." ;;
    *)
      if [ "${OCP_MAJOR}" -gt 4 ] || { [ "${OCP_MAJOR}" -eq 4 ] && [ "${OCP_MINOR}" -ge 20 ]; }; then
        pass "OpenShift ${OCP_VERSION} (Service Mesh 3.5 supports 4.20 and later)."
      else
        stop "OpenShift ${OCP_VERSION} is older than 4.20. Service Mesh 3.5 is not supported on it. Order a newer cluster."
      fi
      ;;
  esac
fi

section "3. Node operating system"
NODE_OS="$(oc get nodes -o jsonpath='{range .items[*]}{.status.nodeInfo.osImage}{"\n"}{end}' 2>/dev/null | sort -u)"
if [ -z "${NODE_OS}" ]; then
  warn "Could not read the node operating system."
else
  printf '%s\n' "${NODE_OS}" | while IFS= read -r line; do info "Node OS: ${line}"; done
  if printf '%s\n' "${NODE_OS}" | grep -Eq '(CoreOS|Linux) 10\.'; then
    warn "RHEL 10 / RHCOS 10 nodes detected. Use the '-rhel10-nodes' variants of files 02 and 03 (see guide, Step 6 and Step 7)."
  else
    pass "No RHEL 10 / RHCOS 10 nodes detected. Use the standard files 02 and 03."
  fi
fi
NOT_READY="$(oc get nodes --no-headers 2>/dev/null | awk '$2 !~ /^Ready/ {print $1}')"
if [ -n "${NOT_READY}" ]; then
  warn "Nodes not Ready: $(printf "%s" "${NOT_READY}" | tr "\n" " ")"
else
  pass "All nodes are Ready."
fi

section "4. OpenShift Service Mesh 2 (must not be in use)"
if crd_exists servicemeshcontrolplanes.maistra.io; then
  SMCP="$(oc get servicemeshcontrolplanes.maistra.io -A --no-headers 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${SMCP}" != "0" ]; then
    stop "A Service Mesh 2 control plane exists (${SMCP} found). Running this demo beside it needs a migration-style setup that is out of scope. Use a cluster without Service Mesh 2."
  else
    warn "The Service Mesh 2 Operator CRDs are installed but no control plane exists. You can continue."
  fi
else
  pass "Service Mesh 2 is not installed."
fi

section "5. Operators"
CSVS="$(oc get clusterserviceversions.operators.coreos.com -n openshift-operators --no-headers -o custom-columns=NAME:.metadata.name,PHASE:.status.phase 2>/dev/null)"
SM_CSV="$(printf '%s\n' "${CSVS}" | awk '$1 ~ /^servicemeshoperator3\./ {print $1" ("$2")"}')"
KIALI_CSV="$(printf '%s\n' "${CSVS}" | awk '$1 ~ /^kiali-operator\./ {print $1" ("$2")"}')"
if [ -n "${SM_CSV}" ]; then
  pass "Service Mesh 3 Operator already installed: ${SM_CSV}. Skip Step 2 (install), but still do its verification."
else
  info "Service Mesh 3 Operator not installed yet. Do Step 2."
fi
if [ -n "${KIALI_CSV}" ]; then
  pass "Kiali Operator already installed: ${KIALI_CSV}. Skip Step 3 (install), but still do its verification."
else
  info "Kiali Operator not installed yet. Do Step 3."
fi
check_package() {
  local pkg="$1" src channels
  src="$(oc get packagemanifests.packages.operators.coreos.com "${pkg}" -n openshift-marketplace -o jsonpath='{.status.catalogSource}' 2>/dev/null)"
  channels="$(oc get packagemanifests.packages.operators.coreos.com "${pkg}" -n openshift-marketplace -o jsonpath='{range .status.channels[*]}{.name}{" "}{end}' 2>/dev/null)"
  if [ -z "${src}" ]; then
    warn "Package '${pkg}' was not found in the software catalog. The Operator cannot be installed until the Red Hat catalog is available."
    return
  fi
  case " ${channels}" in
    *" stable "*) pass "Package '${pkg}' is offered by catalog '${src}' with a 'stable' channel." ;;
    *) warn "Package '${pkg}' found in catalog '${src}' but without a 'stable' channel (channels: ${channels})." ;;
  esac
}
[ -z "${SM_CSV}" ] && check_package servicemeshoperator3
[ -z "${KIALI_CSV}" ] && check_package kiali-ossm

section "6. Existing service meshes (Service Mesh 3)"
REUSE_CNI="no"
if crd_exists istios.sailoperator.io; then
  ISTIOS="$(oc get istios.sailoperator.io -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' 2>/dev/null)"
  if [ -z "${ISTIOS}" ]; then
    pass "No Istio control plane exists yet. The demo mesh will be the only mesh."
  else
    for name in ${ISTIOS}; do
      I_NS="$(oc get istios.sailoperator.io "${name}" -o jsonpath='{.spec.namespace}' 2>/dev/null)"
      I_PROFILE="$(oc get istios.sailoperator.io "${name}" -o jsonpath='{.spec.profile}' 2>/dev/null)"
      I_SEL="$(oc get istios.sailoperator.io "${name}" -o jsonpath='{.spec.values.meshConfig.discoverySelectors}' 2>/dev/null)"
      info "Existing Istio '${name}' in namespace '${I_NS}', profile '${I_PROFILE:-default}', discoverySelectors: ${I_SEL:-NONE}"
      if [ "${name}" = "${MESH_NAME}" ]; then
        warn "An Istio named '${MESH_NAME}' already exists. This looks like an earlier run of this demo. Run scripts/10-check-ready.sh, or clean up first."
        continue
      fi
      if [ "${I_PROFILE}" = "ambient" ]; then
        stop "Istio '${name}' uses ambient mode. Multiple meshes on one cluster are supported in sidecar mode only. Use a cluster without an ambient mesh."
        continue
      fi
      if [ -z "${I_SEL}" ] || [ "${I_SEL}" = "[]" ]; then
        stop "Istio '${name}' has no discoverySelectors, so it watches every namespace and would also claim the demo namespaces. Do not add a second mesh. Use a clean cluster (recommended), or have the mesh owner add discovery selectors first."
      else
        warn "Istio '${name}' already exists with discovery selectors. Confirm by eye that they do NOT match the label partner-mesh=enabled (see guide, Step 1)."
      fi
    done
  fi
  if crd_exists ztunnels.sailoperator.io; then
    ZT="$(oc get ztunnels.sailoperator.io --no-headers 2>/dev/null | wc -l | tr -d ' ')"
    if [ "${ZT}" != "0" ]; then
      stop "A ZTunnel resource exists, which means ambient mode is in use on this cluster. Use a cluster without an ambient mesh."
    fi
  fi
  if crd_exists istiocnis.sailoperator.io; then
    CNI="$(oc get istiocnis.sailoperator.io -o jsonpath='{range .items[*]}{.metadata.name}{" (namespace "}{.spec.namespace}{", state "}{.status.state}{")"}{end}' 2>/dev/null)"
    if [ -n "${CNI}" ]; then
      REUSE_CNI="yes"
      pass "IstioCNI already exists: ${CNI}. Reuse it and SKIP file 02 in Step 6."
    else
      info "No IstioCNI yet. Apply file 02 in Step 6."
    fi
  fi
else
  info "Service Mesh 3 CRDs are not present yet (the Operator is not installed). Re-run this script after Step 2."
fi

section "7. Name collisions"
for ns in "${CP_NS}" "${APP_NS}" "${OUT_NS}"; do
  if ns_exists "${ns}"; then
    warn "Namespace '${ns}' already exists. If it is left over from an earlier run, run scripts/90-cleanup.sh --yes first."
  else
    pass "Namespace '${ns}' is free."
  fi
done
OTHER="$(oc get namespaces -l partner-mesh=enabled -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' 2>/dev/null | grep -v -x -e "${CP_NS}" -e "${APP_NS}")"
if [ -n "${OTHER}" ]; then
  warn "Other namespaces already carry the label partner-mesh=enabled: $(printf "%s" "${OTHER}" | tr "\n" " ")"
else
  pass "No unrelated namespace carries the label partner-mesh=enabled."
fi
if oc get clusterrolebinding partner-kiali-monitoring-rbac >/dev/null 2>&1; then
  warn "ClusterRoleBinding 'partner-kiali-monitoring-rbac' already exists (probably from an earlier run)."
else
  pass "ClusterRoleBinding name 'partner-kiali-monitoring-rbac' is free."
fi
if crd_exists kialis.kiali.io; then
  KIALIS="$(oc get kialis.kiali.io -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"/"}{.metadata.name}{"\n"}{end}' 2>/dev/null)"
  if printf '%s\n' "${KIALIS}" | grep -q -x "${CP_NS}/${KIALI_NAME}"; then
    warn "Kiali instance '${CP_NS}/${KIALI_NAME}' already exists (probably from an earlier run)."
  fi
  OTHER_KIALI="$(printf '%s\n' "${KIALIS}" | grep -v -x -e "${CP_NS}/${KIALI_NAME}" -e '' | tr '\n' ' ')"
  if [ -n "${OTHER_KIALI}" ]; then
    info "Other Kiali instances on this cluster: ${OTHER_KIALI}(the demo adds its own instance and does not touch these)"
  fi
fi

section "8. Monitoring for user-defined projects"
CMC="$(oc get configmap cluster-monitoring-config -n openshift-monitoring -o jsonpath='{.data.config\.yaml}' 2>/dev/null)"
if oc get configmap cluster-monitoring-config -n openshift-monitoring >/dev/null 2>&1; then
  if printf '%s\n' "${CMC}" | grep -Eq '^[[:space:]]*enableUserWorkload:[[:space:]]*true'; then
    pass "User-workload monitoring is already enabled. SKIP the change in Step 4, but still do its verification."
  else
    warn "ConfigMap 'cluster-monitoring-config' exists WITHOUT enableUserWorkload: true. In Step 4 EDIT it (add one line). Do NOT apply file 00, which would overwrite it."
  fi
else
  info "ConfigMap 'cluster-monitoring-config' does not exist. In Step 4 apply file 00."
fi
UWM="$(oc get pods -n openshift-user-workload-monitoring --no-headers 2>/dev/null | awk '$3 == "Running"' | wc -l | tr -d ' ')"
info "Running pods in openshift-user-workload-monitoring: ${UWM}"

summary
info "File 02 (IstioCNI) needed: $([ "${REUSE_CNI}" = "yes" ] && echo "no, reuse the existing IstioCNI" || echo "yes, unless section 6 said the CRDs are not present yet")"
if [ "${STOP_COUNT}" -gt 0 ]; then
  echo "RESULT: STOP. Resolve the STOP lines above before you continue. See the guide, Step 1."
  exit 1
fi
echo "RESULT: OK to continue. Read every WARN line and follow its instruction."
exit 0
