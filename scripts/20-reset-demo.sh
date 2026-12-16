#!/usr/bin/env bash
# Returns the demo to its clean starting state by removing only the scenario resources
# (everything under manifests/demo). The mesh, the application, the gateway and Kiali stay.
# Safe to run at any time and as often as you like.
#
# Usage:  bash scripts/20-reset-demo.sh

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"
require_oc

if ! ns_exists "${APP_NS}"; then
  echo "Namespace '${APP_NS}' does not exist. Nothing to reset."
  exit 0
fi

# Routing rules are removed before the DestinationRule they refer to, so that no request
# is ever routed to a subset that no longer exists.
oc delete virtualservices.networking.istio.io reviews ratings -n "${APP_NS}" --ignore-not-found
oc delete destinationrules.networking.istio.io reviews -n "${APP_NS}" --ignore-not-found
oc delete authorizationpolicies.security.istio.io details-allow-productpage -n "${APP_NS}" --ignore-not-found
oc delete peerauthentications.security.istio.io default -n "${APP_NS}" --ignore-not-found

echo
echo "Remaining Istio configuration in ${APP_NS} (expected: Gateway partner-bookinfo-gateway and VirtualService bookinfo only):"
oc get gateways.networking.istio.io,virtualservices.networking.istio.io,destinationrules.networking.istio.io,peerauthentications.security.istio.io,authorizationpolicies.security.istio.io -n "${APP_NS}" -o name
echo
echo "Reset complete. Wait about 10 seconds, then refresh the product page a few times:"
echo "reviews should again alternate between no stars, black stars and red stars."
