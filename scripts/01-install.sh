#!/usr/bin/env bash
# One-command installer for the Service Mesh partner demo.
#
# It runs the same commands as the reference guide, in the same order, and waits
# after each one until the cluster reports that the step is finished.
# Safe to run again: everything is created with "oc apply", so a second run only
# repairs what is missing.
#
# Usage:
#   bash scripts/01-install.sh                 run every stage
#   bash scripts/01-install.sh --from mesh     continue from one stage to the end
#   bash scripts/01-install.sh gateway         run a single stage
#   bash scripts/01-install.sh --list          show the stage names
#
# Stages: preflight operators monitoring namespaces cni mesh telemetry app gateway clients kiali ready

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"

STAGES="preflight operators monitoring namespaces cni mesh telemetry app gateway clients kiali ready"
OP_NS="openshift-operators"
WAIT="${WAIT_SECONDS:-600}"      # longest wait for any single item, in seconds
M="${KIT_DIR}/manifests"

step() { printf '\n==== Stage %s: %s ====\n' "$1" "$2"; }
ok()   { printf 'OK    %s\n' "$*"; }
note() { printf 'NOTE  %s\n' "$*"; }
die() {
  printf '\nFAILED in stage "%s": %s\n' "${CURRENT_STAGE:-?}" "$*" >&2
  printf 'Nothing was rolled back. After fixing the cause, continue with:\n  bash scripts/01-install.sh --from %s\n' "${CURRENT_STAGE:-preflight}" >&2
  exit 1
}
# run <command...>: show the command, run it, stop the script if it fails.
run() {
  printf '+ %s\n' "$*"
  "$@" || die "command failed: $*"
}
# wait_until <seconds> <description> <command...>: repeat a quiet check until it succeeds.
wait_until() {
  local limit="$1" what="$2" waited=0
  shift 2
  until "$@" >/dev/null 2>&1; do
    if [ "${waited}" -ge "${limit}" ]; then return 1; fi
    if [ $((waited % 30)) -eq 0 ]; then printf '...   waiting for %s (%ss)\n' "${what}" "${waited}"; fi
    sleep 5
    waited=$((waited + 5))
  done
  return 0
}

csv_succeeded() {  # csv_succeeded <name-prefix>
  oc get clusterserviceversions.operators.coreos.com -n "${OP_NS}" --no-headers \
    -o custom-columns=NAME:.metadata.name,PHASE:.status.phase 2>/dev/null |
    awk -v p="$1" 'index($1, p".") == 1 && $2 == "Succeeded" {found = 1} END {exit found ? 0 : 1}'
}
csv_present() {  # csv_present <name-prefix>
  oc get clusterserviceversions.operators.coreos.com -n "${OP_NS}" --no-headers \
    -o custom-columns=NAME:.metadata.name 2>/dev/null |
    awk -v p="$1" 'index($1, p".") == 1 {found = 1} END {exit found ? 0 : 1}'
}
rhel10_nodes() {
  oc get nodes -o jsonpath='{range .items[*]}{.status.nodeInfo.osImage}{"\n"}{end}' 2>/dev/null |
    grep -Eq '(CoreOS|Linux) 10\.'
}
state_is() {  # state_is <resource/name> <state>
  [ "$(oc get "$1" -o jsonpath='{.status.state}' 2>/dev/null)" = "$2" ]
}
# Pods of the application namespace that are running without the istio-proxy sidecar.
pods_without_sidecar() {
  oc get pods -n "${APP_NS}" --field-selector=status.phase=Running \
    -o jsonpath='{range .items[*]}{.metadata.name}{"|"}{range .spec.initContainers[*]}{.name}{","}{end}{range .spec.containers[*]}{.name}{","}{end}{"|"}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null |
    awk -F'|' 'NF >= 2 && $1 != "" && $3 == "" && ("," $2) !~ /,istio-proxy,/ {print $1}'
}
rollout() {  # rollout <namespace> <deployment...>
  local ns="$1" d
  shift
  for d in "$@"; do
    run oc rollout status "deployment/${d}" -n "${ns}" --timeout="${WAIT}s"
  done
}

stage_preflight() {
  step preflight "check that this cluster can host the demo (read-only)"
  bash "${SCRIPT_DIR}/00-preflight.sh" || die "the preflight check reported STOP. Read the STOP lines above."
}

install_operator() {  # install_operator <display name> <csv prefix> <subscription file> <crd...>
  local title="$1" prefix="$2" file="$3" crd
  shift 3
  if csv_present "${prefix}"; then
    ok "${title} is already installed. Not installing it again."
  else
    run oc apply -f "${file}"
  fi
  wait_until "${WAIT}" "${title} to finish installing" csv_succeeded "${prefix}" ||
    die "${title} did not reach the phase Succeeded within ${WAIT}s. Look at: oc get clusterserviceversions.operators.coreos.com,installplans.operators.coreos.com -n ${OP_NS}"
  for crd in "$@"; do
    wait_until 120 "resource type ${crd}" crd_exists "${crd}" || die "resource type ${crd} was not created by the Operator."
    run oc wait --for=condition=Established "crd/${crd}" --timeout=120s
  done
  ok "${title} is installed and its resource types exist."
}

stage_operators() {
  step operators "install the Service Mesh 3 Operator and the Kiali Operator"
  install_operator "Red Hat OpenShift Service Mesh 3 Operator" servicemeshoperator3 \
    "${M}/operators/subscription-servicemesh3.yaml" \
    istios.sailoperator.io istiocnis.sailoperator.io istiorevisions.sailoperator.io
  install_operator "Kiali Operator" kiali-operator \
    "${M}/operators/subscription-kiali.yaml" kialis.kiali.io
}

stage_monitoring() {
  step monitoring "enable OpenShift monitoring for user-defined projects"
  local cm="cluster-monitoring-config" ns="openshift-monitoring" current backup tmp
  if ! oc get configmap "${cm}" -n "${ns}" >/dev/null 2>&1; then
    run oc apply -f "${M}/platform/00-cluster-monitoring-config.yaml"
  else
    current="$(oc get configmap "${cm}" -n "${ns}" -o jsonpath='{.data.config\.yaml}' 2>/dev/null)"
    if printf '%s\n' "${current}" | grep -Eq '^[[:space:]]*enableUserWorkload:[[:space:]]*true'; then
      ok "User-workload monitoring is already enabled. Nothing changed."
    else
      # The ConfigMap belongs to the lab. Keep a copy, then add one line and leave the rest untouched.
      backup="${KIT_DIR}/backup-${cm}-$(date +%Y%m%d-%H%M%S).yaml"
      oc get configmap "${cm}" -n "${ns}" -o yaml > "${backup}" || die "could not save a backup of ${cm}."
      note "Existing ${cm} saved to ${backup}"
      tmp="$(mktemp)"
      if printf '%s\n' "${current}" | grep -Eq '^enableUserWorkload:'; then
        printf '%s\n' "${current}" | sed -E 's/^enableUserWorkload:.*/enableUserWorkload: true/' > "${tmp}"
      else
        case "$(printf '%s' "${current}" | tr -d '[:space:]')" in
          ''|'{}') printf 'enableUserWorkload: true\n' > "${tmp}" ;;
          *) { printf 'enableUserWorkload: true\n'; printf '%s\n' "${current}"; } > "${tmp}" ;;
        esac
      fi
      run oc set data "configmap/${cm}" -n "${ns}" --from-file="config.yaml=${tmp}"
      rm -f "${tmp}"
    fi
  fi
  uwm_running() {
    oc get pods -n openshift-user-workload-monitoring --no-headers 2>/dev/null |
      awk '$1 ~ /^prometheus-user-workload-/ && $3 == "Running" {found = 1} END {exit found ? 0 : 1}'
  }
  if wait_until 300 "the user-workload Prometheus pods" uwm_running; then
    ok "User-workload monitoring is running."
  else
    note "The user-workload Prometheus pods are not running yet. The installation continues; the readiness check at the end looks again."
  fi
}

stage_namespaces() {
  step namespaces "create and label the three demo namespaces"
  run oc apply -f "${M}/platform/01-namespaces.yaml"
  run oc get namespaces -l "${DEMO_LABEL}" --show-labels
}

stage_cni() {
  step cni "make sure the Istio CNI plugin exists (one per cluster, shared by all meshes)"
  crd_exists istiocnis.sailoperator.io || die "the Service Mesh Operator is not installed. Run the stage 'operators' first."
  if oc get istiocnis.sailoperator.io default >/dev/null 2>&1; then
    ok "IstioCNI 'default' already exists. Reusing it, nothing applied."
  elif rhel10_nodes; then
    note "RHEL 10 / RHCOS 10 nodes detected. Using the native nftables variant."
    run oc apply -f "${M}/platform/02-istiocni-rhel10-nodes.yaml"
  else
    run oc apply -f "${M}/platform/02-istiocni.yaml"
  fi
  wait_until "${WAIT}" "IstioCNI 'default' to become Healthy" state_is istiocnis.sailoperator.io/default Healthy ||
    die "IstioCNI 'default' is not Healthy. Look at: oc describe istiocnis.sailoperator.io default"
  ok "IstioCNI 'default' is Healthy."
}

stage_mesh() {
  step mesh "create the Istio control plane '${MESH_NAME}'"
  ns_exists "${CP_NS}" || die "namespace ${CP_NS} does not exist. Run the stage 'namespaces' first."
  if rhel10_nodes; then
    run oc apply -f "${M}/platform/03-istio-partner-mesh-rhel10-nodes.yaml"
  else
    run oc apply -f "${M}/platform/03-istio-partner-mesh.yaml"
  fi
  wait_until "${WAIT}" "Istio '${MESH_NAME}' to become Healthy" state_is "istios.sailoperator.io/${MESH_NAME}" Healthy ||
    die "Istio '${MESH_NAME}' is not Healthy. Look at: oc describe istios.sailoperator.io ${MESH_NAME}"
  rollout "${CP_NS}" "istiod-${MESH_NAME}"
  ok "Control plane '${MESH_NAME}' is Healthy."
}

stage_telemetry() {
  step telemetry "connect the control plane to OpenShift monitoring"
  run oc apply -f "${M}/platform/04-monitoring-control-plane.yaml"
}

stage_app() {
  step app "deploy the Bookinfo sample application into the mesh"
  local missing
  run oc apply -n "${APP_NS}" -f "${M}/platform/05-bookinfo.yaml"
  rollout "${APP_NS}" details-v1 ratings-v1 reviews-v1 reviews-v2 reviews-v3 productpage-v1
  missing="$(pods_without_sidecar)"
  if [ -n "${missing}" ]; then
    note "Some pods started without the sidecar. Restarting the application once so that the proxy is injected."
    run oc rollout restart deployment -n "${APP_NS}"
    rollout "${APP_NS}" details-v1 ratings-v1 reviews-v1 reviews-v2 reviews-v3 productpage-v1
    sleep 5
    missing="$(pods_without_sidecar)"
    [ -z "${missing}" ] || die "pods still have no istio-proxy sidecar: $(printf '%s' "${missing}" | tr '\n' ' '). Check the namespace labels: oc get namespace ${APP_NS} --show-labels"
  fi
  ok "All application pods carry the istio-proxy sidecar."
  run oc apply -f "${M}/platform/06-monitoring-bookinfo.yaml"
}

stage_gateway() {
  step gateway "install the ingress gateway, its routing rules and the HTTPS Route"
  local host code tries=0
  run oc apply -f "${M}/platform/07-ingress-gateway.yaml"
  rollout "${APP_NS}" "${GATEWAY_NAME}"
  run oc apply -f "${M}/platform/08-bookinfo-gateway-routing.yaml"
  run oc apply -f "${M}/platform/09-route.yaml"
  route_has_host() { [ -n "$(oc get route "${ROUTE_NAME}" -n "${APP_NS}" -o jsonpath='{.spec.host}' 2>/dev/null)" ]; }
  wait_until 60 "the Route to receive its host name" route_has_host
  host="$(oc get route "${ROUTE_NAME}" -n "${APP_NS}" -o jsonpath='{.spec.host}' 2>/dev/null)"
  [ -n "${host}" ] || die "the Route '${ROUTE_NAME}' has no host name. Look at: oc describe route ${ROUTE_NAME} -n ${APP_NS}"
  if command -v curl >/dev/null 2>&1; then
    code="000"
    while [ "${tries}" -lt 12 ]; do
      code="$(curl -k -s -o /dev/null -w '%{http_code}' --max-time 10 "https://${host}/productpage" 2>/dev/null)"
      [ "${code}" = "200" ] && break
      tries=$((tries + 1))
      sleep 5
    done
    if [ "${code}" = "200" ]; then
      ok "The product page answers with HTTP 200 through the Route."
    else
      note "The product page returned HTTP ${code} from this terminal. Open the URL in a browser; the readiness check at the end tests it again."
    fi
  fi
  ok "Bookinfo URL: https://${host}/productpage"
}

stage_clients() {
  step clients "start the two helper pods that live outside the mesh"
  run oc apply -f "${M}/platform/11-outside-clients.yaml"
  rollout "${OUT_NS}" plain-client traffic-generator
}

stage_kiali() {
  step kiali "deploy the Kiali console for this mesh"
  local host
  crd_exists kialis.kiali.io || die "the Kiali Operator is not installed. Run the stage 'operators' first."
  run oc apply -f "${M}/platform/10-kiali.yaml"
  wait_until "${WAIT}" "the Kiali Operator to create the deployment" oc get deployment "${KIALI_NAME}" -n "${CP_NS}" ||
    die "the Kiali Operator did not create the deployment '${KIALI_NAME}'. Look at: oc describe kialis.kiali.io ${KIALI_NAME} -n ${CP_NS}"
  rollout "${CP_NS}" "${KIALI_NAME}"
  wait_until 120 "the Kiali route" oc get route "${KIALI_NAME}" -n "${CP_NS}" || note "The Kiali route does not exist yet."
  host="$(oc get route "${KIALI_NAME}" -n "${CP_NS}" -o jsonpath='{.spec.host}' 2>/dev/null)"
  ok "Kiali URL: https://${host}"
}

stage_ready() {
  step ready "final readiness check"
  bash "${SCRIPT_DIR}/10-check-ready.sh" || die "the readiness check reported STOP lines. Each line names what to look at."
}

run_stage() {
  CURRENT_STAGE="$1"
  case "$1" in
    preflight) stage_preflight ;;
    operators) stage_operators ;;
    monitoring) stage_monitoring ;;
    namespaces) stage_namespaces ;;
    cni) stage_cni ;;
    mesh) stage_mesh ;;
    telemetry) stage_telemetry ;;
    app) stage_app ;;
    gateway) stage_gateway ;;
    clients) stage_clients ;;
    kiali) stage_kiali ;;
    ready) stage_ready ;;
    *) echo "Unknown stage '$1'. Stages: ${STAGES}" >&2; exit 2 ;;
  esac
}

is_stage() { case " ${STAGES} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

case "${1:-all}" in
  --list|-l) echo "${STAGES}"; exit 0 ;;
  --help|-h) sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

require_oc
[ -d "${M}/platform" ] || { echo "STOP  The folder 'manifests' was not found next to 'scripts'. Run this from the kit folder." >&2; exit 1; }

case "${1:-all}" in
  all)
    for s in ${STAGES}; do run_stage "${s}"; done
    ;;
  --from)
    is_stage "${2:-}" || { echo "Usage: bash scripts/01-install.sh --from <stage>. Stages: ${STAGES}" >&2; exit 2; }
    started="no"
    for s in ${STAGES}; do
      [ "${s}" = "$2" ] && started="yes"
      [ "${started}" = "yes" ] && run_stage "${s}"
    done
    ;;
  *)
    run_stage "$1"
    ;;
esac

printf '\nDone.\n'
