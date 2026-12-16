# Red Hat OpenShift Service Mesh 3.5 Partner Demo Kit

Edition 2.2, 16 December 2026

A small, independent service mesh demo that you build on top of a Red Hat Demo Platform (RHDP) OpenShift cluster, version 4.20 or later. The guides are written for the RHDP lab "Getting Started with OpenShift" (catalog name "OCP4 Getting Started Workshop") and work on any other RHDP OpenShift cluster with cluster-admin access. The cluster is used only as a platform; the demo does not reuse any application the lab already contains.

## Which document to open

| You want to | Open | Length |
|---|---|---|
| Build the environment quickly with copy-and-paste commands | `1-QUICK-IMPLEMENTATION.md` | Short |
| Present the demo: the pitch, and for each scenario why to show it, the steps, and what to say | `2-DEMO-DELIVERY.md` | Short |
| Understand every step, file and term in depth, or build by hand | `reference/Service-Mesh-Partner-Demo-Guide.md` (also as Word) | Long |
| See what was tested and what was not | `reference/VALIDATION.md` | Short |

## The short version

```bash
git clone https://github.com/YOUR-GITHUB-USER/ossm-partner-demo.git
cd ossm-partner-demo
oc login --token=... --server=...     # copied from the OpenShift console
bash scripts/01-install.sh            # builds everything, ends with RESULT: READY
```

## What is in the kit

| Path | Purpose |
|---|---|
| `scripts/01-install.sh` | Builds the whole environment in twelve stages. Safe to run again; can continue from any stage |
| `scripts/00-preflight.sh` | Read-only check of the cluster before anything is changed |
| `scripts/10-check-ready.sh` | Proves the environment is ready to present |
| `scripts/20-reset-demo.sh` | Removes scenario changes and returns to the starting state |
| `scripts/30-show.sh` | Short commands for the live demo: addresses, version count, test calls, page timing |
| `scripts/90-cleanup.sh` | Removes everything the demo created. Requires `--yes` |
| `manifests/operators/` | Subscriptions for the Service Mesh 3 Operator and the Kiali Operator |
| `manifests/platform/` | Files 00 to 11: the mesh, the application, the gateway, monitoring and Kiali |
| `manifests/demo/` | Files 20 to 27: the live scenarios |

## Names the kit creates

| Object | Name |
|---|---|
| Istio control plane | `partner-mesh` in namespace `partner-mesh-system` |
| Application namespace | `partner-bookinfo` |
| Namespace for clients outside the mesh | `partner-mesh-outside` |
| Kiali | `partner-kiali` in namespace `partner-mesh-system` |
| Istio CNI | `default` in namespace `istio-cni` (created only if the cluster does not already have one) |

All three demo namespaces carry the label `app.kubernetes.io/part-of=partner-mesh-demo`. The cleanup script refuses to delete a namespace that lacks this label.

## Honest status

The content was checked against the current Red Hat documentation and validated by machine against a simulated OpenShift control plane. It has not been executed end to end inside an RHDP cluster. Treat your first run as the acceptance test; `reference/VALIDATION.md` lists exactly what was and was not tested.

## Third-party content

`manifests/platform/05-bookinfo.yaml` is the Bookinfo sample of the Istio project as published in the OpenShift Service Mesh repository (https://raw.githubusercontent.com/openshift-service-mesh/istio/release-1.24/samples/bookinfo/platform/kube/bookinfo.yaml), licensed under the Apache License 2.0. The kit contains no passwords, tokens or other secrets.
