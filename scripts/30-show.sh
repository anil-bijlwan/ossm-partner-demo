#!/usr/bin/env bash
# Short commands for the live demo. Each one prints the real command first and then runs
# it, so the audience sees exactly what is executed and you never have to type or paste a
# long line on stage. Nothing here changes the cluster; these commands only read and call.
#
# Usage:
#   bash scripts/30-show.sh urls       print the Bookinfo and Kiali addresses
#   bash scripts/30-show.sh count      20 page requests, counted per version of "reviews"
#   bash scripts/30-show.sh outside    call productpage from a pod outside the mesh
#   bash scripts/30-show.sh ratings    call details from the ratings service
#   bash scripts/30-show.sh time       time one request for the product page

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${SCRIPT_DIR}/lib.sh"

usage() { sed -n '6,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }
show() { printf '+ %s\n' "$*"; }
route_host() { oc get route "$1" -n "$2" -o jsonpath='{.spec.host}' 2>/dev/null; }

# Sets HOST to the public host name of the Bookinfo route, or stops with a clear message.
need_host() {
  HOST="$(route_host "${ROUTE_NAME}" "${APP_NS}")"
  if [ -z "${HOST}" ]; then
    echo "STOP  The route '${ROUTE_NAME}' in '${APP_NS}' was not found. Is the demo installed? Run: bash scripts/10-check-ready.sh" >&2
    exit 1
  fi
}

# in_pod <namespace> <deployment> <container or ""> <curl arguments...>
# Runs curl inside a pod and prints what curl printed. Error text goes to the file ERRFILE,
# because this function is called inside $( ), where a variable would be lost.
ERRFILE="$(mktemp)"
trap 'rm -f "${ERRFILE}"' EXIT
in_pod() {
  local ns="$1" deploy="$2" container="$3"
  shift 3
  if [ -n "${container}" ]; then
    oc exec "deployment/${deploy}" -n "${ns}" -c "${container}" -- curl "$@" 2>"${ERRFILE}"
  else
    oc exec "deployment/${deploy}" -n "${ns}" -- curl "$@" 2>"${ERRFILE}"
  fi
}
# Prints the saved error text, if there is any, in brackets on one line.
print_err() {
  local err
  err="$(tr '\n' ' ' < "${ERRFILE}" | sed 's/[[:space:]]*$//')"
  [ -z "${err}" ] || echo "          (${err})"
}

case "${1:-}" in
  urls)
    require_oc
    need_host
    echo "Bookinfo: https://${HOST}/productpage"
    KHOST="$(route_host "${KIALI_NAME}" "${CP_NS}")"
    if [ -n "${KHOST}" ]; then
      echo "Kiali:    https://${KHOST}"
    else
      echo "Kiali:    route '${KIALI_NAME}' not found in '${CP_NS}'"
    fi
    ;;

  count)
    require_oc
    need_host
    show "20 times: curl -k -s https://${HOST}/productpage | grep -o 'reviews-v[123]' | head -n 1"
    RESULT="$(for _ in $(seq 1 20); do
      curl -k -s --max-time 10 "https://${HOST}/productpage" | grep -o 'reviews-v[123]' | head -n 1
    done | sort | uniq -c)"
    if [ -n "${RESULT}" ]; then
      printf '%s\n' "${RESULT}"
    else
      echo "No reviews version was found in 20 page requests. Open the page in the browser to see what it shows."
      exit 1
    fi
    ;;

  outside)
    require_oc
    URL="http://productpage.${APP_NS}.svc.cluster.local:9080/productpage"
    show "oc exec deployment/plain-client -n ${OUT_NS} -- curl -s -o /dev/null -w '%{http_code}' --max-time 5 ${URL}"
    CODE="$(in_pod "${OUT_NS}" plain-client "" -s -o /dev/null -w '%{http_code}' --max-time 5 "${URL}")"
    case "${CODE}" in
      200) echo "HTTP 200  The pod outside the mesh reached productpage in plain text." ;;
      000) echo "HTTP 000  No HTTP answer. The connection was closed before any reply."
           echo "          With STRICT mutual TLS this is the expected result: the caller has no mesh certificate."
           print_err ;;
      "")  echo "The call could not be started."; print_err; exit 1 ;;
      *)   echo "HTTP ${CODE}"; print_err ;;
    esac
    ;;

  ratings)
    require_oc
    URL="http://details:9080/details/0"
    show "oc exec deployment/ratings-v1 -n ${APP_NS} -c ratings -- curl -s -o /dev/null -w '%{http_code}' --max-time 5 ${URL}"
    CODE="$(in_pod "${APP_NS}" ratings-v1 ratings -s -o /dev/null -w '%{http_code}' --max-time 5 "${URL}")"
    case "${CODE}" in
      200) echo "HTTP 200  ratings is allowed to call details." ;;
      403) echo "HTTP 403  ratings is not allowed to call details. The answer from the proxy:"
           BODY="$(in_pod "${APP_NS}" ratings-v1 ratings -s --max-time 5 "${URL}")"
           echo "          ${BODY}" ;;
      "")  echo "The call could not be started."; print_err; exit 1 ;;
      *)   echo "HTTP ${CODE}"; print_err ;;
    esac
    ;;

  time)
    require_oc
    need_host
    show "curl -k -s -o /dev/null -w 'HTTP %{http_code} in %{time_total}s' https://${HOST}/productpage"
    curl -k -s -o /dev/null --max-time 30 -w 'HTTP %{http_code} in %{time_total}s\n' "https://${HOST}/productpage"
    ;;

  -h|--help|"")
    usage
    ;;

  *)
    echo "Unknown command '$1'." >&2
    usage >&2
    exit 2
    ;;
esac
