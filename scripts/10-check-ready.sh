#!/usr/bin/env bash
# Readiness check for the Service Mesh partner demo.
# Run it after the implementation steps, and again 15 minutes before every live demo.
# It reads cluster state and sends a few test requests. It changes nothing.
#
# Usage:  bash scripts/10-check-ready.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"
require_oc

# deploy_ready <namespace> <deployment>: PASS when all desired replicas are available.
deploy_ready() {
  local ns="$1" name="$2" want have
  want="$(oc get deployment "${name}" -n "${ns}" -o jsonpath='{.spec.replicas}' 2>/dev/null)"
  have="$(oc get deployment "${name}" -n "${ns}" -o jsonpath='{.status.availableReplicas}' 2>/dev/null)"
  if [ -z "${want}" ]; then
    stop "Deployment '${name}' not found in namespace '${ns}'."
  elif [ "${have:-0}" = "${want}" ] && [ "${want}" != "0" ]; then
    pass "Deployment ${ns}/${name}: ${have}/${want} available."
  else
    stop "Deployment ${ns}/${name}: ${have:-0}/${want} available."
  fi
}

section "1. Control plane"
ISTIO_STATE="$(oc get istios.sailoperator.io "${MESH_NAME}" -o jsonpath='{.status.state}' 2>/dev/null)"
ISTIO_VERSION="$(oc get istios.sailoperator.io "${MESH_NAME}" -o jsonpath='{.spec.version}' 2>/dev/null)"
if [ "${ISTIO_STATE}" = "Healthy" ]; then
  pass "Istio '${MESH_NAME}' is Healthy (version ${ISTIO_VERSION})."
else
  stop "Istio '${MESH_NAME}' state is '${ISTIO_STATE:-not found}', expected 'Healthy'."
fi
CNI_STATE="$(oc get istiocnis.sailoperator.io default -o jsonpath='{.status.state}' 2>/dev/null)"
if [ "${CNI_STATE}" = "Healthy" ]; then
  pass "IstioCNI 'default' is Healthy."
else
  stop "IstioCNI 'default' state is '${CNI_STATE:-not found}', expected 'Healthy'."
fi
deploy_ready "${CP_NS}" "istiod-${MESH_NAME}"
for ns in "${CP_NS}" "${APP_NS}"; do
  if [ "$(oc get namespace "${ns}" -o jsonpath='{.metadata.labels.partner-mesh}' 2>/dev/null)" = "enabled" ]; then
    pass "Namespace '${ns}' has the discovery label partner-mesh=enabled."
  else
    stop "Namespace '${ns}' is missing the label partner-mesh=enabled."
  fi
done
if [ "$(oc get namespace "${APP_NS}" -o jsonpath='{.metadata.labels.istio\.io/rev}' 2>/dev/null)" = "${MESH_NAME}" ]; then
  pass "Namespace '${APP_NS}' has the injection label istio.io/rev=${MESH_NAME}."
else
  stop "Namespace '${APP_NS}' is missing the label istio.io/rev=${MESH_NAME}."
fi
if [ -n "$(oc get namespace "${APP_NS}" -o jsonpath='{.metadata.labels.istio-injection}' 2>/dev/null)" ]; then
  stop "Namespace '${APP_NS}' carries the label istio-injection, which overrides istio.io/rev. Remove it: oc label namespace ${APP_NS} istio-injection-"
fi

section "2. Application and sidecars"
for d in details-v1 ratings-v1 reviews-v1 reviews-v2 reviews-v3 productpage-v1 "${GATEWAY_NAME}"; do
  deploy_ready "${APP_NS}" "${d}"
done
PODS="$(oc get pods -n "${APP_NS}" --field-selector=status.phase=Running -o jsonpath='{range .items[*]}{.metadata.name}{"|"}{range .spec.initContainers[*]}{.name}{","}{end}{range .spec.containers[*]}{.name}{","}{end}{"|"}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null)"
if [ -z "${PODS}" ]; then
  stop "No running pods found in '${APP_NS}'."
else
  MISSING=""
  COUNT=0
  while IFS='|' read -r pod containers deleting; do
    [ -z "${pod}" ] && continue
    # Pods that are shutting down (for example during a rollout) are ignored.
    [ -n "${deleting}" ] && continue
    COUNT=$((COUNT + 1))
    case ",${containers}" in
      *",istio-proxy,"*) ;;
      *) MISSING="${MISSING} ${pod}" ;;
    esac
  done <<PODLIST
${PODS}
PODLIST
  if [ -z "${MISSING}" ]; then
    pass "All ${COUNT} running pods in '${APP_NS}' have an istio-proxy container."
  else
    stop "Pods WITHOUT an istio-proxy container:${MISSING}. Fix: oc rollout restart deployment -n ${APP_NS}"
  fi
fi

section "3. Ingress"
EP="$(oc get endpointslices.discovery.k8s.io -n "${APP_NS}" -l "kubernetes.io/service-name=${GATEWAY_NAME}" -o jsonpath='{.items[*].endpoints[?(@.conditions.ready==true)].addresses[*]}' 2>/dev/null)"
if [ -n "${EP}" ]; then
  pass "Gateway Service '${GATEWAY_NAME}' has ready endpoints: ${EP}"
else
  stop "Gateway Service '${GATEWAY_NAME}' has no ready endpoints (its selector does not match a ready gateway pod). See Step 11."
fi
HOST="$(oc get route "${ROUTE_NAME}" -n "${APP_NS}" -o jsonpath='{.spec.host}' 2>/dev/null)"
if [ -z "${HOST}" ]; then
  stop "Route '${ROUTE_NAME}' not found in '${APP_NS}', or it has no host yet (Step 13)."
else
  info "Bookinfo URL: https://${HOST}/productpage"
  if command -v curl >/dev/null 2>&1; then
    CODE="$(curl -k -s -o /dev/null -w '%{http_code}' --max-time 20 "https://${HOST}/productpage")"
    if [ "${CODE}" = "200" ]; then
      pass "Product page through the Route returns HTTP 200."
    else
      warn "Product page through the Route returned HTTP ${CODE} from this machine. Open the URL in a browser to confirm."
    fi
  else
    info "curl is not installed on this machine. Open the URL in a browser to confirm."
  fi
fi

section "4. Outside clients"
deploy_ready "${OUT_NS}" plain-client
deploy_ready "${OUT_NS}" traffic-generator
GEN_LOG="$(oc logs deployment/traffic-generator -n "${OUT_NS}" --tail=5 2>/dev/null)"
if printf '%s\n' "${GEN_LOG}" | grep -q 'HTTP 200'; then
  pass "The traffic generator is receiving HTTP 200 through the ingress gateway."
else
  warn "The last traffic generator lines do not show HTTP 200: $(printf '%s' "${GEN_LOG}" | tail -n 1)"
fi
OUT_CONTAINERS="$(oc get pods -n "${OUT_NS}" -o jsonpath='{range .items[*]}{range .spec.initContainers[*]}{.name}{","}{end}{range .spec.containers[*]}{.name}{","}{end}{end}' 2>/dev/null)"
case ",${OUT_CONTAINERS}" in
  *",istio-proxy,"*) stop "A pod in '${OUT_NS}' has an istio-proxy. The outside clients must stay outside the mesh." ;;
  *) pass "Pods in '${OUT_NS}' have no sidecar (they are outside the mesh, as intended)." ;;
esac

section "5. Observability"
for kind in telemetries.telemetry.istio.io/enable-prometheus-metrics servicemonitors.monitoring.coreos.com/istiod-monitor podmonitors.monitoring.coreos.com/istio-proxies-monitor; do
  if oc get "${kind}" -n "${CP_NS}" >/dev/null 2>&1; then
    pass "${kind} exists in '${CP_NS}'."
  else
    stop "${kind} is missing in '${CP_NS}' (Step 8)."
  fi
done
if oc get podmonitors.monitoring.coreos.com/istio-proxies-monitor -n "${APP_NS}" >/dev/null 2>&1; then
  pass "PodMonitor istio-proxies-monitor exists in '${APP_NS}'."
else
  stop "PodMonitor istio-proxies-monitor is missing in '${APP_NS}' (Step 10)."
fi
UWM="$(oc get pods -n openshift-user-workload-monitoring --no-headers 2>/dev/null | awk '$3 == "Running"' | wc -l | tr -d ' ')"
if [ "${UWM}" != "0" ]; then
  pass "User-workload monitoring is running (${UWM} pods)."
else
  stop "No running pods in openshift-user-workload-monitoring (Step 4)."
fi
deploy_ready "${CP_NS}" "${KIALI_NAME}"
KIALI_HOST="$(oc get route "${KIALI_NAME}" -n "${CP_NS}" -o jsonpath='{.spec.host}' 2>/dev/null)"
if [ -n "${KIALI_HOST}" ]; then
  info "Kiali URL: https://${KIALI_HOST}"
else
  stop "Kiali route '${KIALI_NAME}' not found in '${CP_NS}' (Step 14)."
fi

section "6. Demo starting state"
TRUST="$(oc get configmap "istio-${MESH_NAME}" -n "${CP_NS}" -o jsonpath='{.data.mesh}' 2>/dev/null | awk '$1 == "trustDomain:" {print $2}')"
if [ -z "${TRUST}" ] || [ "${TRUST}" = "cluster.local" ]; then
  pass "Mesh trust domain is cluster.local (matches manifests/demo/24-details-authz.yaml)."
else
  warn "Mesh trust domain is '${TRUST}', not cluster.local. Edit the principal in manifests/demo/24-details-authz.yaml before scenario 5."
fi
LEFT=""
for r in virtualservices.networking.istio.io/reviews virtualservices.networking.istio.io/ratings destinationrules.networking.istio.io/reviews peerauthentications.security.istio.io/default authorizationpolicies.security.istio.io/details-allow-productpage; do
  if oc get "${r}" -n "${APP_NS}" >/dev/null 2>&1; then LEFT="${LEFT} ${r##*.io/}(${r%%.*})"; fi
done
if [ -z "${LEFT}" ]; then
  pass "No scenario resources are applied. The demo is at its clean starting state."
else
  warn "Scenario resources are still applied:${LEFT}. Run scripts/20-reset-demo.sh before the live demo."
fi

summary
if [ "${STOP_COUNT}" -gt 0 ]; then
  echo "RESULT: NOT READY. Fix the STOP lines above (each names the guide step to revisit)."
  exit 1
fi
echo "RESULT: READY. Metrics and the Kiali graph need a few minutes of traffic before they fill in."
exit 0
