# Red Hat OpenShift Service Mesh 3.5 Partner Demo

## Implementation and Delivery Guide

| | |
|---|---|
| Edition | 2.2, 16 December 2026 |
| Product baseline | Red Hat OpenShift Service Mesh 3.5 (sidecar mode) on OpenShift Container Platform 4.20 or later |
| Audience | Presales architects and partner engineers who will build the demo themselves and then present it |
| Platform | The Red Hat Demo Platform (RHDP) lab "Getting Started with OpenShift" (catalog name "OCP4 Getting Started Workshop"), or any other RHDP OpenShift cluster, with cluster-admin access. The cluster is used only as a platform; the demo does not reuse any application that the lab already contains |
| Time needed | About 60 to 90 minutes to implement on a ready cluster; 25 to 30 minutes to present |
| Companion kit | The folder `ossm-partner-demo` (manifests and scripts) delivered with this guide |

---

## 1. Read this first

### 1.1 What you will have at the end

A small, self-contained service mesh that you built yourself, step by step, on top of a lab cluster:

- your own Istio control plane, named `partner-mesh`, that only watches the namespaces you give it
- the Bookinfo sample application (six small services) running inside that mesh
- an ingress gateway and an HTTPS URL to open the application in a browser
- metrics flowing into OpenShift monitoring, and a Kiali console that draws the live traffic
- five short demo scenarios (plus one optional) that each prove one business benefit of a mesh, without changing a single line of application code

### 1.2 How every step is written

Each implementation step uses the same layout, so you always know where to look:

| Heading | What it tells you |
|---|---|
| Objective | The one thing this step achieves |
| What it is | A plain-language explanation of the component you are about to create |
| Why we do it | The reason the step exists and what would break without it |
| New terms | Any word that appears for the first time, explained before you use it |
| Actions | The exact commands, plus the web console path where one exists |
| What the fields mean | A walk through the important lines of the YAML |
| Check | How to prove the step worked, with the expected output |
| If it does not work | The most likely causes and their fixes |

Commands are written for a Linux or macOS terminal (or the lab bastion) and are meant to be copied whole. Always run them from inside the `ossm-partner-demo` folder.

### 1.3 Verification status of this guide

This matters, so it is stated plainly.

| Checked how | What was checked |
|---|---|
| Against current Red Hat documentation | Every product statement, resource definition and procedure. The documentation was re-read on 15 December 2026 and each claim links to its source page |
| By machine, outside a lab | Every YAML file was applied, with strict field validation, to a real Kubernetes 1.33 API server (the Kubernetes level of OpenShift 4.20) loaded with the Service Mesh 3.5, Kiali, monitoring, Route and Operator Lifecycle Manager resource definitions. The Istio files also passed the Istio 1.31.4 configuration analyzer. All scripts and all commands in this guide were run with the OpenShift 4.20 command-line client against that test server, including the failure branches of the scripts. That server has no worker nodes, so commands that need a running container or a real router (`oc exec`, `oc logs`, and requests to the application URL) were checked for syntax only |
| Not checked | The guide has not been executed end to end inside an RHDP cluster. Things that only a real cluster can prove (image pulls, sidecar injection, the Operators reconciling, the Kiali graph, the exact timings in the optional scenario 6) are therefore marked "expected", and Step 16 is a full dress rehearsal that you must complete before you present to a partner |

Treat the first run as the acceptance test. Section 9 gives you a record sheet for it.

---

## 2. Service mesh in plain language

### 2.1 The problem a mesh solves

Modern applications are split into many small services that call each other over the network. That split brings four recurring problems:

1. Security. Calls between services inside a cluster are usually plain text, and any pod can call any other pod.
2. Reliability. One slow service can stall every service that depends on it unless each team writes its own timeouts and retries.
3. Release risk. Sending "a little" traffic to a new version normally needs extra load balancer or application logic.
4. Visibility. Nobody has one picture of who calls whom, how often, how fast, and with how many errors.

Without a mesh, every application team solves these on its own, in its own language and library, and keeps the solutions consistent by hand. Red Hat describes the alternative this way: Service Mesh handles these concerns at the infrastructure level, so application code stays focused on business logic ([Decide if a service mesh fits your needs](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_decide_if_service_mesh_fits)).

### 2.2 What a service mesh is

A service mesh is an infrastructure layer that sits between your services and manages how they communicate. Red Hat OpenShift Service Mesh adds a transparent layer on existing distributed applications without requiring any changes to the application code. It works by intercepting the traffic between services, where it can redirect, modify, or create requests ([Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview)).

A helpful picture: think of every service as an office, and of the mesh as a trained receptionist placed at the door of every office. Staff inside keep working as before. The receptionists check identity badges, speak to each other over a secure line, follow routing instructions from head office, and note every visit. Head office can change the rules for all receptionists at once.

### 2.3 The two halves: control plane and data plane

| Half | In the picture | In the product | What it does |
|---|---|---|---|
| Control plane | Head office | A component called `istiod` | Turns your rules into proxy configuration, issues short-lived certificates to workloads for mutual TLS, and tracks services, pods and endpoints |
| Data plane | The receptionists | Envoy proxies | Intercepts network traffic entering, leaving or flowing between services, and carries out the decisions of the control plane |

Source: [Service Mesh architecture: control plane and data plane](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_architecture_control_data_plane).

### 2.4 What Red Hat OpenShift Service Mesh adds

OpenShift Service Mesh is based on the open source Istio project. Red Hat adds testing, packaging and support, lifecycle management through Operators, and integration with the OpenShift monitoring stack, web console and security infrastructure ([Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview)).

Its four core features, and where this demo shows each one:

| Core feature | What it means | Shown in |
|---|---|---|
| Zero-trust security | Every service receives a cryptographic identity; traffic is encrypted and authenticated with mutual TLS; authorization policies decide who may call whom | Scenarios 4 and 5 |
| Traffic management | Control the flow of calls between services and make them more reliable | Scenarios 2, 3 and 6 |
| Policy enforcement | Apply organizational rules to service interactions without changing code | Scenario 5 |
| Telemetry | See dependencies, traffic flow and problems from automatically generated metrics | Scenario 1, and visible throughout |

Component versions in the 3.5 stream, taken from the [component version tables](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/whats_new-openshift_service_mesh_component_versions):

| Service Mesh | Operator | Istio, IstioCNI | Envoy | Kiali Operator and Server | OpenShift |
|---|---|---|---|---|---|
| 3.5.1 | 3.5.1 | 1.31.4 | 1.39.6 | 2.33.2 | 4.20 and later |
| 3.5.0 | 3.5.0 | 1.31.1 | 1.39.2 | 2.33.1 | 4.20 and later |

Your lab may install a later maintenance release from the same `stable` channel. That is expected; Step 7 records the exact version you received.

### 2.5 Why it matters to a partner

| If the customer says | The mesh answer | Scenario |
|---|---|---|
| "Auditors want proof that internal traffic is encrypted" | Mutual TLS switched on by policy, not by code, and visible in Kiali | 4 |
| "Any pod can call our payment service" | Identity-based allow rules enforced at the receiving proxy | 5 |
| "Releases are risky, so we release rarely" | Shift 20 percent of traffic to a new version, watch it, roll back in seconds | 2 and 3 |
| "One slow dependency takes the whole page down" | Timeouts applied by the mesh, uniformly | 6 |
| "We cannot see how our services depend on each other" | A live topology built from traffic that is really flowing | 1 |

For a partner, the value is repeatability: one platform capability that works the same for Java, Python, Node.js or anything else, instead of one library per language and per team.

### 2.6 When a mesh fits, and when it does not

Red Hat suggests considering a mesh when you have multiple services that need encrypted, authenticated communication, a requirement for consistent security and traffic policies across teams, a need for visibility into service-to-service traffic, or growing operational complexity as the number of services increases ([Decide if a service mesh fits your needs](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_decide_if_service_mesh_fits)).

Be honest with partners about the other side. A mesh adds components to operate, and in sidecar mode it adds a proxy to every pod, which costs some CPU and memory. A single application with two or three services and no compliance pressure may not need one.

### 2.7 Sidecar mode and ambient mode

Service Mesh 3 supports two data plane designs ([Comparison of sidecar and ambient deployment modes](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_sidecar_ambient_deployment_modes_comparison)):

| | Sidecar mode | Ambient mode |
|---|---|---|
| Where the proxy runs | An Envoy proxy container injected into each application pod | A shared node agent (`ztunnel`) for encryption, plus optional waypoint proxies for HTTP-level features |
| Joining the mesh | Needs injection and a pod restart | A namespace label, no restart |
| Resource cost | More CPU and memory per pod | Lower |
| Main configuration API | Classic Istio APIs or Gateway API | Mainly Kubernetes Gateway API |

This demo uses sidecar mode on purpose. It is the mode where the classic Istio resources (`VirtualService`, `DestinationRule`) used in the scenarios apply directly, it lets you show the proxy inside the pod, and running an independent second mesh on a shared cluster is supported in sidecar mode only ([Isolate workloads with independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes)). Mention ambient mode as the lower-overhead alternative, and keep it out of this demo.

---

## 3. Glossary

Every term is explained again at the step where it first appears. This table is for quick reference while presenting.

| Term | Meaning |
|---|---|
| Operator | Software that installs and manages another piece of software on OpenShift on your behalf. You describe what you want in a resource; the Operator makes it so and keeps it so |
| Software Catalog | The place in the OpenShift console where Operators are found and installed. Older consoles call it OperatorHub |
| Operator Lifecycle Manager (OLM) | The OpenShift component that installs Operators and keeps them updated |
| Subscription | The OLM record that says "install this Operator from this catalog and follow this update channel" |
| Custom resource (CR) | A new kind of object that an Operator teaches the cluster to understand, for example `Istio` or `Kiali` |
| Istio | The open source service mesh project that OpenShift Service Mesh is based on |
| `Istio` resource | The custom resource that asks the Service Mesh Operator to deploy one control plane |
| istiod | The control plane program itself |
| IstioRevision | The record of one concrete control plane deployment. Workloads refer to it by name to choose their control plane |
| `IstioCNI` resource | Asks the Operator to deploy the Istio CNI plugin, a node-level agent that sets up traffic redirection for mesh pods, so application pods need no elevated privileges |
| Envoy | The proxy program used in the data plane |
| Sidecar | A helper container that runs next to the application container in the same pod. Here it is the Envoy proxy, in a container named `istio-proxy` |
| Sidecar injection | The automatic addition of the proxy to a pod when the pod is created |
| Discovery selector | A label rule that tells a control plane which namespaces to watch |
| Gateway (ingress gateway) | A standalone Envoy proxy at the edge of the mesh that receives traffic from outside |
| Gateway injection | The way Service Mesh 3 creates a gateway: you write a normal Deployment and the control plane fills in the proxy |
| `Gateway` resource | Istio configuration that tells a gateway proxy which ports and host names to accept |
| `VirtualService` | Istio configuration that holds routing rules: where requests for a service go, in what proportions, with what timeouts |
| `DestinationRule` | Istio configuration that names groups of pods of a service (subsets), usually one per version |
| Subset | A named group of pods of one service, selected by label |
| Route | The OpenShift object that publishes a service on an external host name through the OpenShift router |
| Mutual TLS (mTLS) | Encryption where both sides prove their identity with certificates |
| `PeerAuthentication` | Istio security resource that sets whether workloads accept plain text, mutual TLS, or both |
| `AuthorizationPolicy` | Istio security resource that allows or denies requests based on who is calling and what is asked |
| Principal | The identity of a workload in the mesh, derived from its service account |
| Trust domain | The first part of every mesh identity. The default is `cluster.local` |
| User-workload monitoring | The part of OpenShift monitoring that collects metrics from your own projects |
| `ServiceMonitor`, `PodMonitor` | Resources that tell OpenShift monitoring which services or pods to collect metrics from |
| `Telemetry` | Istio resource that configures what metrics the proxies produce and for which provider |
| Kiali | The observability console for the mesh: topology graph, health, configuration validation |
| Canary release | Sending a small share of real traffic to a new version before moving everyone to it |
| Fault injection | Deliberately adding delays or errors in the mesh to test how an application copes |

---

## 4. What you will build

### 4.1 Architecture

```text
                        Browser (you, the audience)
                                     |
                                     | HTTPS
                      +--------------v--------------+
                      | OpenShift router            |
                      | Route "partner-bookinfo"    |
                      +--------------+--------------+
                                     | HTTP
+------------------------------------|---------------------------------------+
| namespace partner-bookinfo         |     labels: partner-mesh=enabled      |
| (inside the mesh)                  |             istio.io/rev=partner-mesh |
|                     +--------------v--------------+                        |
|                     | partner-ingressgateway      | <-- traffic-generator  |
|                     | (Envoy, gateway injection)  |     (outside the mesh) |
|                     +--------------+--------------+                        |
|                                    | mutual TLS between all proxies        |
|                           +--------v--------+                              |
|                           |   productpage   |                              |
|                           +---+---------+---+                              |
|                               |         |                                  |
|                     +---------v-+   +---v-------------------------+        |
|                     | details   |   | reviews v1 (no stars)       |        |
|                     +-----------+   | reviews v2 (black stars) -+ |        |
|                                     | reviews v3 (red stars) ---+ |        |
|                                     +---------------------------|-+        |
|                                                          +------v---+      |
|     every pod = application + istio-proxy sidecar        | ratings  |      |
|                                                          +----------+      |
+------------------------------------^---------------------------------------+
                                     | configuration and certificates
+------------------------------------|---------------------------------------+
| namespace partner-mesh-system      |     label: partner-mesh=enabled       |
|   istiod-partner-mesh (control plane)       partner-kiali (Kiali console)  |
+----------------------------------------------------------------------------+

namespace partner-mesh-outside (NOT in the mesh): plain-client, traffic-generator
namespace istio-cni: Istio CNI node agent, shared by every mesh on the cluster
OpenShift monitoring (user-workload Prometheus + Thanos) <--- metrics --- proxies, istiod
```

### 4.2 Names used everywhere

| Item | Name |
|---|---|
| `Istio` resource, and therefore revision name | `partner-mesh` |
| Control plane namespace | `partner-mesh-system` |
| Application namespace | `partner-bookinfo` |
| Namespace for clients outside the mesh | `partner-mesh-outside` |
| Discovery label | `partner-mesh=enabled` |
| Injection label | `istio.io/rev=partner-mesh` |
| Ingress gateway (Deployment, Service, ServiceAccount) | `partner-ingressgateway` |
| Route to the application | `partner-bookinfo` |
| Kiali instance | `partner-kiali` |

The names are deliberately unusual. A shared lab cluster may already contain an `istio-system` namespace, a `bookinfo` namespace or a Kiali called `kiali`; none of those names are touched.

### 4.3 What is in the kit

```text
ossm-partner-demo/
  README.md                    landing page: which guide to open
  1-QUICK-IMPLEMENTATION.md    short copy-and-paste build, one installer command
  2-DEMO-DELIVERY.md           short presenter guide: what to show and what to say
  reference/
    Service-Mesh-Partner-Demo-Guide.md     this guide
    Service-Mesh-Partner-Demo-Guide.docx   the same guide as a Word document
    VALIDATION.md                          what was tested and how
  manifests/
    operators/   subscription-servicemesh3.yaml, subscription-kiali.yaml   (optional CLI install)
    platform/    00 ... 11   everything Steps 4 to 15 create, in order
    demo/        20 ... 27   the live scenarios
  scripts/
    00-preflight.sh     read-only check before you start
    01-install.sh       runs Steps 1 to 16 in one go (see the quick guide)
    10-check-ready.sh   proves the environment is ready to present
    20-reset-demo.sh    removes scenario changes, back to the starting state
    30-show.sh          short forms of the test commands, used by the delivery guide
    90-cleanup.sh       removes everything the demo created
```

This guide walks through every step by hand so that you understand each one. If you only need the environment built, `bash scripts/01-install.sh` runs the same commands in the same order.

### 4.4 Scope and support status

Everything used here is listed as generally available in the Service Mesh 3.5 feature support tables: traffic shifting, `VirtualService`, `DestinationRule`, timeouts and gateway injection ([Istio traffic management](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_istio_traffic_management)), mutual TLS, `PeerAuthentication` and `AuthorizationPolicy` ([security features](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_security_features)), metrics through user-workload monitoring ([observability features](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_observability_features)) and Kiali ([consoles and dashboards](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_consoles_and_dashboards)).

One nuance for the optional scenario 6: it uses the `fault` field of a `VirtualService` to slow a service down on purpose. `VirtualService` is generally available, but fault injection is not listed as its own line in the support table, so present it as a test aid and keep the timeout as the feature you are showing.

Left out on purpose, so that nothing unsupported or fragile is shown: ambient mode, distributed tracing, multi-cluster, upgrades, the OpenShift console mesh plugin (it supports only one Kiali instance per cluster, see [the console plugin page](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_about_console_plugin)), and every [Technology Preview feature](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/whats_new-openshift_service_mesh_version_3_5_technology_preview_features).

---

## 5. Implementation

Work through the steps in order. Do not skip the "Check" of a step, even when the step itself was skipped because the lab already provides the component.

| Step | What you do | Typical time |
|---|---|---|
| 0 | Get the lab, the kit and a logged-in terminal | 10 min plus lab provisioning |
| 1 | Run the preflight check | 5 min |
| 2 | Install the Service Mesh 3 Operator | 5 min |
| 3 | Install the Kiali Operator | 5 min |
| 4 | Enable monitoring for user-defined projects | 5 min |
| 5 | Create and label the namespaces | 2 min |
| 6 | Deploy the Istio CNI plugin | 3 min |
| 7 | Deploy the Istio control plane | 3 min |
| 8 | Connect the control plane to monitoring | 2 min |
| 9 | Deploy Bookinfo into the mesh | 5 min |
| 10 | Connect the application namespace to monitoring | 1 min |
| 11 | Install the ingress gateway | 3 min |
| 12 | Tell the gateway where to send traffic | 2 min |
| 13 | Publish the gateway with a Route | 2 min |
| 14 | Start the clients outside the mesh | 2 min |
| 15 | Deploy Kiali | 5 min |
| 16 | Readiness check and dress rehearsal | 20 min |

### Step 0. Get the lab, the kit and a logged-in terminal

**Objective.** Have an OpenShift cluster, the kit folder on a machine with the `oc` command, and a cluster-admin login.

**What it is.** RHDP (Red Hat Demo Platform) provisions temporary OpenShift clusters from a catalog. `oc` is the OpenShift command-line client.

**Why we do it.** Every later step needs the cluster-admin role, because Operators and several resources in this demo are cluster-wide.

**Actions.**

1. In RHDP, order the lab "Getting Started with OpenShift" (catalog name "OCP4 Getting Started Workshop"). It is a developer workshop with student accounts; this demo uses only its cluster and needs its administrator login, not a student account such as `user1`. Labs stop automatically after some hours, so plan the build in one sitting. When the lab is ready, note the console URL and the administrator user name and password that RHDP gives you.
2. Log in to the OpenShift web console with those credentials.
3. Get a terminal that has `oc`. Use a terminal that the lab offers, or the web terminal of the console if its icon is shown in the top bar, or your own laptop: in the console, click the question mark icon at the top right, then **Command Line Tools**, and download `oc` for your operating system. If that terminal is not on your laptop, fetch the kit from GitHub as shown in Guide 1, Block 2, and skip action 4.
4. Unpack the kit and enter the folder:

```bash
unzip ossm-partner-demo.zip
cd ossm-partner-demo
```

5. In the console, click your user name at the top right, then **Copy login command**, then **Display Token**. Copy the complete `oc login --token=... --server=...` line and run it in your terminal.

**Check.**

```bash
oc whoami
oc whoami --show-server
oc version
```

Expected: your admin user name, the API URL of your lab, and a server version of 4.20 or later.

**If it does not work.**

| Symptom | Fix |
|---|---|
| `oc: command not found` | Install `oc` as described in action 3 and make sure it is on your `PATH` |
| Certificate warning during `oc login` | Lab clusters often use their own certificate authority. Answer `y` to continue |
| The scripts are "not executable" | Start them with `bash`, as this guide does, for example `bash scripts/00-preflight.sh` |

---

### Step 1. Run the preflight check

**Objective.** Find out, before changing anything, whether this cluster can host the demo and which optional branches of the later steps apply to you.

**What it is.** `scripts/00-preflight.sh` only reads information (`oc get` and `oc auth can-i`). It prints one line per check, marked `PASS`, `WARN`, `STOP` or `INFO`.

**Why we do it.** You were asked to use the lab cluster only as a platform. That cluster may already contain a service mesh for its own storyline. Two meshes can share a cluster, but only under conditions that Red Hat documents: every mesh must use sidecar mode, every `Istio` resource must have a unique name, and every mesh must have discovery selectors that do not overlap with the others ([Isolate workloads with independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes)). The preflight checks exactly these conditions so that you do not disturb what is already there.

**New terms.**

- Discovery selector: a label rule on a control plane. The control plane only watches namespaces whose labels match. A control plane without one watches every namespace in the cluster.
- Service Mesh 2: the previous product generation (resource kind `ServiceMeshControlPlane`). It is a different architecture and is not used here.

**Actions.**

```bash
bash scripts/00-preflight.sh
```

**How to read the result.**

| Line | Meaning | What you do |
|---|---|---|
| `PASS` | Fine | Nothing |
| `INFO` | A fact to note | Copy versions into the acceptance record (section 9) |
| `WARN ... RHEL 10 / RHCOS 10 nodes detected` | Nodes need native nftables | In Steps 6 and 7 use the files ending in `-rhel10-nodes.yaml` |
| `PASS ... IstioCNI already exists` | The cluster already has the shared CNI plugin | In Step 6 skip the "apply" action and only run the check |
| `PASS ... Operator already installed` | The lab installed it | In Step 2 or 3 skip the install and only run the check |
| `WARN ... Istio '<name>' already exists with discovery selectors` | Another mesh is present and is scoped | Look at the selectors printed on the `INFO` line above it. If they do not select the label `partner-mesh=enabled`, continue |
| `WARN ... exists WITHOUT enableUserWorkload` | Monitoring is configured, but not for user projects | In Step 4 follow case B (edit, do not overwrite) |
| `STOP ... has no discoverySelectors` | The existing mesh watches all namespaces and would also claim yours | Do not continue on this cluster. See below |
| `STOP ... ambient` or `STOP ... ZTunnel` | An ambient mesh exists; a second mesh is supported with sidecar mode only | Do not continue on this cluster. See below |
| `STOP ... Service Mesh 2 control plane exists` | Out of scope | Do not continue on this cluster. See below |
| `STOP ... older than 4.20` | Service Mesh 3.5 needs OpenShift 4.20 or later | Order a newer cluster |

**If the result is STOP.** Do not try to "fix" the lab's own mesh; that would change someone else's storyline and is not supported as a quick edit. Order a plain OpenShift 4.20 (or later) cluster with cluster-admin access from the RHDP catalog instead, and start again at Step 0. On a plain cluster the demo mesh is simply the only mesh, and every step in this guide applies unchanged.

**Check.** The last line reads `RESULT: OK to continue`. Re-run the script after Step 2, because the mesh checks in its section 6 can only run once the Service Mesh Operator has installed its resource types.

---

### Step 2. Install the Red Hat OpenShift Service Mesh 3 Operator

**Objective.** Teach the cluster what an `Istio` and an `IstioCNI` resource are, and install the software that acts on them.

**What it is.** The Red Hat OpenShift Service Mesh 3 Operator (its upstream name is the Sail Operator) installs and manages Istio control planes. Installing the Operator does not create a mesh yet; it only makes it possible to ask for one.

**Why we do it.** In Service Mesh 3 the control plane is created from an `Istio` resource, and only this Operator understands that resource.

**New terms.**

- Operator: software that manages other software for you on OpenShift.
- Software Catalog: where the console lists installable Operators.
- Update channel: a stream of Operator versions. `stable` always carries the latest supported release.
- Approval strategy: `Automatic` lets OLM install updates without asking.
- ClusterServiceVersion (CSV): the record of one installed Operator version. Its phase `Succeeded` means the Operator is running.

**Actions (web console, recommended because it is what partners will see).** Skip to "Check" if the preflight reported the Operator as already installed.

1. Go to **Ecosystem**, then **Software Catalog**. (In older consoles: **Operators**, then **OperatorHub**.)
2. Type `Service Mesh` in the filter box.
3. Click **Red Hat OpenShift Service Mesh 3 Operator**. Make sure the tile is provided by Red Hat and is version 3, not version 2.
4. Click **Install**.
5. Keep the settings: update channel **stable**, installation mode **All namespaces on the cluster**, installed namespace **openshift-operators**, update approval **Automatic**.
6. Click **Install** and wait for the message that the Operator is ready for use.

These are the settings given in the product documentation ([Install the Service Mesh Operator](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_installing_operator)).

**Actions (command line alternative).** Use this or the console, not both.

```bash
oc get packagemanifests.packages.operators.coreos.com servicemeshoperator3 -n openshift-marketplace
oc apply -f manifests/operators/subscription-servicemesh3.yaml
```

The first command proves that the catalog offers the package under the name the file expects. The file contains:

```yaml
apiVersion: operators.coreos.com/v1alpha1
kind: Subscription
metadata:
  name: servicemeshoperator3
  namespace: openshift-operators
spec:
  channel: stable
  installPlanApproval: Automatic
  name: servicemeshoperator3
  source: redhat-operators
  sourceNamespace: openshift-marketplace
```

**What the fields mean.** `name` is the package to install; `source` and `sourceNamespace` say which catalog it comes from (the Red Hat catalog); `channel` and `installPlanApproval` are the same two choices you make in the console.

**Check.** Wait one to three minutes, then:

```bash
oc get clusterserviceversions.operators.coreos.com -n openshift-operators
oc get crd istios.sailoperator.io istiocnis.sailoperator.io istiorevisions.sailoperator.io
bash scripts/00-preflight.sh
```

Expected: a line starting with `servicemeshoperator3.v3.5.` and the phase `Succeeded`; three resource definitions listed; and the preflight still ending in `RESULT: OK to continue`. In the console the same information is under **Ecosystem**, **Installed Operators**, with status **Succeeded**.

**If it does not work.**

| Symptom | Fix |
|---|---|
| Phase stays `Installing` or `Pending` for more than five minutes | `oc get pods -n openshift-operators` and `oc get installplans.operators.coreos.com -n openshift-operators`. A pod in `ImagePullBackOff` means the cluster cannot reach the Red Hat registry; that is a lab problem, so order a new environment |
| The package is not in the catalog | `oc get catalogsources.operators.coreos.com -n openshift-marketplace` should list `redhat-operators`. If it is missing, the lab has a restricted catalog; use another catalog item |
| You installed "Service Mesh 2" by mistake | Uninstall it from **Installed Operators** before continuing |

---

### Step 3. Install the Kiali Operator

**Objective.** Install the Operator that will later deploy the Kiali console.

**What it is.** Kiali is the observability console for the mesh. The Kiali Operator provided by Red Hat installs and manages Kiali servers from a `Kiali` resource.

**Why we do it.** The topology graph is the most persuasive screen in this demo. Installing the Operator early also lets it finish while you do the next steps.

**New terms.** Kiali: a web console that draws which service calls which, with health, traffic rates and security indicators.

**Actions (web console).** Skip to "Check" if the preflight reported it as already installed.

1. Go to **Ecosystem**, then **Software Catalog**, and type `Kiali`.
2. Choose **Kiali Operator** provided by Red Hat. Do not choose the Community version; Red Hat supports only its own build ([Visualize mesh traffic with Kiali](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_kiali_about)).
3. Click **Install**, keep channel **stable**, **All namespaces on the cluster**, namespace **openshift-operators**, approval **Automatic**, and click **Install**.

**Actions (command line alternative).**

```bash
oc get packagemanifests.packages.operators.coreos.com kiali-ossm -n openshift-marketplace
oc apply -f manifests/operators/subscription-kiali.yaml
```

**Check.**

```bash
oc get clusterserviceversions.operators.coreos.com -n openshift-operators
oc get crd kialis.kiali.io
```

Expected: a line starting with `kiali-operator.v2.33.` (or later) with phase `Succeeded`, and the `kialis.kiali.io` definition listed.

**If it does not work.** The same checks as in Step 2 apply.

---

### Step 4. Enable monitoring for user-defined projects

**Objective.** Make OpenShift monitoring collect metrics from your own namespaces, not only from the platform.

**What it is.** OpenShift ships a monitoring stack (Prometheus and Thanos). By default it watches only platform components. One setting, `enableUserWorkload: true`, starts a second Prometheus that watches user projects ([Enabling monitoring for user-defined projects](https://docs.redhat.com/en/documentation/monitoring_stack_for_red_hat_openshift/4.20/html/configuring_user_workload_monitoring/preparing-to-configure-the-monitoring-stack-uwm)).

**Why we do it.** Service Mesh 3 does not bring its own Prometheus. The mesh metrics, and therefore the whole Kiali graph, come from OpenShift monitoring ([Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only)). Without this step Kiali opens but the graph stays empty.

**New terms.**

- ConfigMap: a Kubernetes object that stores configuration text.
- Prometheus: the metrics database. Thanos: the query layer that gives one view over the platform and the user Prometheus.

**Actions.** First look at what is there:

```bash
oc get configmap cluster-monitoring-config -n openshift-monitoring -o yaml
```

Then follow exactly one case.

Case A. The command answers `NotFound`. Create the ConfigMap:

```bash
oc apply -f manifests/platform/00-cluster-monitoring-config.yaml
```

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: cluster-monitoring-config
  namespace: openshift-monitoring
data:
  config.yaml: |
    enableUserWorkload: true
```

Case B. The ConfigMap exists and its `config.yaml` does not contain `enableUserWorkload: true`. Do not apply the file, because that would erase the existing settings. Edit instead:

```bash
oc edit configmap cluster-monitoring-config -n openshift-monitoring
```

Add the line `enableUserWorkload: true` directly under `config.yaml: |`, at the same indentation as the other top-level keys in that block (or simply as the first line of the block if it is otherwise empty), then save and quit. (Console alternative: **Workloads**, **ConfigMaps**, project `openshift-monitoring`, open `cluster-monitoring-config`, **YAML** tab.)

Case C. The line is already there. Change nothing.

**Check.** Within about two minutes:

```bash
oc get pods -n openshift-user-workload-monitoring
```

Expected: pods named `prometheus-operator-...`, `prometheus-user-workload-0` (and `-1`) and `thanos-ruler-user-workload-0` (and `-1`), all `Running`.

**If it does not work.**

| Symptom | Fix |
|---|---|
| No pods appear | Look at the ConfigMap again. The line must be inside the `config.yaml` text block and spelled exactly `enableUserWorkload: true` |
| Pods stay `Pending` | The cluster is short of capacity. `oc describe pod <name> -n openshift-user-workload-monitoring` shows the reason at the bottom |

---

### Step 5. Create and label the namespaces

**Objective.** Create the three namespaces of the demo and give them the labels that connect them to the mesh.

**What it is.** A namespace (OpenShift calls it a project) is a named compartment for resources. A label is a `key=value` tag on an object. In a mesh, labels on namespaces do two separate jobs, and mixing them up is the most common beginner mistake:

| Label | Job | Read by |
|---|---|---|
| `partner-mesh=enabled` | "Control plane, please watch this namespace" (discovery) | istiod, through its discovery selector |
| `istio.io/rev=partner-mesh` | "Please add a proxy to every new pod here" (injection) | the sidecar injector of the `partner-mesh` control plane |

**Why we do it.** The namespaces are created before the control plane on purpose. When istiod starts in Step 7, the namespaces it should watch already carry the right label, and Kiali later finds them the same way. The control plane namespace also gets the discovery label, as the documentation requires ([Focus mesh resources on specific namespaces](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_scoping_service_mesh_with_discoveryselectors)).

**New terms.**

- Revision: the name of one concrete control plane deployment. With the default update strategy it equals the name of the `Istio` resource, here `partner-mesh`.
- `istio-injection=enabled`: an older, simpler injection label. It only works when the `Istio` resource is called `default`, and if both labels are present it overrides `istio.io/rev` ([Deploy a mesh in sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_istio_deployment)). This demo never uses it.

**Actions.**

```bash
oc apply -f manifests/platform/01-namespaces.yaml
```

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: partner-mesh-system
  labels:
    partner-mesh: enabled
    app.kubernetes.io/part-of: partner-mesh-demo
---
apiVersion: v1
kind: Namespace
metadata:
  name: partner-bookinfo
  labels:
    partner-mesh: enabled
    istio.io/rev: partner-mesh
    app.kubernetes.io/part-of: partner-mesh-demo
---
apiVersion: v1
kind: Namespace
metadata:
  name: partner-mesh-outside
  labels:
    app.kubernetes.io/part-of: partner-mesh-demo
```

The file is used instead of `oc new-project` so that no lab-specific project template (quotas, network policies) is added behind your back.

**What the fields mean.** `partner-mesh-system` is watched but has no injection label, because the control plane itself needs no sidecar. `partner-bookinfo` has both labels. `partner-mesh-outside` has neither, so it stays outside the mesh. The label `app.kubernetes.io/part-of` is only a tag that lets the cleanup script recognise what it created.

**Check.**

```bash
oc get namespaces -l app.kubernetes.io/part-of=partner-mesh-demo --show-labels
```

Expected: three namespaces, `Active`, with the labels described above.

**If it does not work.** If a namespace already existed with other content, the preflight warned you. Run `bash scripts/90-cleanup.sh --yes` only if you are sure it is left over from your own earlier run.

---

### Step 6. Deploy the Istio CNI plugin

**Objective.** Make sure the cluster has the node-level agent that connects pods to their sidecar.

**What it is.** CNI stands for Container Network Interface, the plug-in mechanism Kubernetes uses to set up pod networking. The Istio CNI plugin runs as one pod on every node (a DaemonSet). When a mesh pod starts, the plugin writes the network rules that send the pod's traffic through its sidecar. It is created from an `IstioCNI` resource, and the Operator manages its lifecycle separately from the control plane ([Custom resources overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_service_mesh_deployment_resources)).

**Why we do it.** Without the plugin, traffic would bypass the proxy, or every application pod would need elevated privileges to set up the redirection itself. With it, application pods run under the normal restricted security settings of OpenShift.

**New terms.**

- DaemonSet: a workload that runs one copy on every node.
- Cluster-scoped resource: a resource that does not live in a namespace. `IstioCNI` and `Istio` are both cluster-scoped, so their commands have no `-n`.

**Rules to know.** A cluster has one `IstioCNI`, its name must be `default`, and all meshes on the cluster share it ([Isolate workloads with independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes)).

**Actions.** Look first:

```bash
oc get istiocnis.sailoperator.io
```

If a resource named `default` is listed, the lab already has it. Do not apply anything and go to "Check".

If nothing is listed, create it. On clusters with RHEL 10 or RHCOS 10 nodes (the preflight told you) use `02-istiocni-rhel10-nodes.yaml` instead, which adds `nativeNftables: true` as the documentation requires for those nodes.

```bash
oc apply --dry-run=server -f manifests/platform/02-istiocni.yaml
oc apply -f manifests/platform/02-istiocni.yaml
```

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: istio-cni
---
apiVersion: sailoperator.io/v1
kind: IstioCNI
metadata:
  name: default
spec:
  namespace: istio-cni
```

The first command is a server-side dry run: the cluster validates the file completely and reports any error, but stores nothing. From here on, use it whenever you want to be sure before applying.

**What the fields mean.** `metadata.name: default` is mandatory. `spec.namespace` is where the DaemonSet runs; it must be a different namespace from the control plane.

**Check.**

```bash
oc wait --for=jsonpath='{.status.state}'=Healthy istiocnis.sailoperator.io/default --timeout=300s
oc get istiocnis.sailoperator.io
oc get pods -n "$(oc get istiocnis.sailoperator.io default -o jsonpath='{.spec.namespace}')"
```

Expected: `condition met`, a `STATUS` of `Healthy`, and one `istio-cni-node-...` pod per node, all `Running`.

**If it does not work.**

| Symptom | Fix |
|---|---|
| `metadata.name must be 'default'` | You changed the name. Use the file as delivered |
| State is `Reconciling` for several minutes | `oc describe istiocnis.sailoperator.io default` shows the reason under Conditions. Then check `oc get pods -n istio-cni` |
| The wait times out on RHEL 10 nodes | Delete the resource and apply the `-rhel10-nodes` variant |

---

### Step 7. Deploy the Istio control plane

**Objective.** Create your own control plane, `partner-mesh`, limited to your namespaces.

**What it is.** The `Istio` resource is your order form to the Operator: "run one control plane, in this namespace, with this configuration". The Operator answers by creating an `IstioRevision` and a deployment called `istiod-partner-mesh`.

**Why we do it.** This is the brain of the mesh. It will inject proxies, hand out certificates and push every rule you apply during the demo. The discovery selector keeps it from touching anything else on the shared cluster. Note that discovery selectors limit what the control plane watches; they are a scoping tool and, as the documentation states, not a security boundary ([Focus mesh resources on specific namespaces](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_scoping_service_mesh_with_discoveryselectors)).

**New terms.**

- istiod: the control plane program.
- Update strategy `InPlace`: the control plane is updated where it is, and the revision name stays equal to the `Istio` name. That is why workloads join with `istio.io/rev=partner-mesh`.
- meshConfig: the block of mesh-wide settings inside the `Istio` resource.

**Actions.** On RHEL 10 or RHCOS 10 nodes use `03-istio-partner-mesh-rhel10-nodes.yaml` instead.

```bash
oc apply --dry-run=server -f manifests/platform/03-istio-partner-mesh.yaml
oc apply -f manifests/platform/03-istio-partner-mesh.yaml
```

```yaml
apiVersion: sailoperator.io/v1
kind: Istio
metadata:
  name: partner-mesh
spec:
  namespace: partner-mesh-system
  updateStrategy:
    type: InPlace
  values:
    meshConfig:
      discoverySelectors:
        - matchLabels:
            partner-mesh: enabled
```

Console alternative: **Ecosystem**, **Installed Operators**, **Red Hat OpenShift Service Mesh 3 Operator**, tab **Istio**, **Create Istio**, **YAML view**, paste the content, **Create**.

**What the fields mean.**

| Field | Meaning |
|---|---|
| `metadata.name: partner-mesh` | The name of the mesh and, with `InPlace`, of its revision. It must be unique on the cluster |
| `spec.namespace` | Where istiod runs. It must already exist (Step 5) |
| `spec.version` | Not set on purpose. The Operator fills in the Istio version it ships by default, so the file can never ask for a version your Operator does not have |
| `spec.values.meshConfig.discoverySelectors` | Watch only namespaces labelled `partner-mesh=enabled` |

**Check.**

```bash
oc wait --for=jsonpath='{.status.state}'=Healthy istios.sailoperator.io/partner-mesh --timeout=300s
oc get istios.sailoperator.io
oc get istiorevisions.sailoperator.io
oc get pods -n partner-mesh-system
```

Expected: `condition met`; the `partner-mesh` line shows status `Healthy` and a version such as `v1.31.4`; a revision named `partner-mesh`; and a pod `istiod-partner-mesh-...` that is `1/1 Running`. Write the version into the acceptance record.

**If it does not work.**

| Symptom | Fix |
|---|---|
| `unknown field` on apply | The file was edited and a field name is misspelled. Restore the delivered file |
| State `Reconciling` or `Error` | `oc describe istios.sailoperator.io partner-mesh` (read Conditions), then `oc get events -n partner-mesh-system --sort-by=.lastTimestamp` |
| No istiod pod, and conditions mention the namespace | The namespace `partner-mesh-system` does not exist. Redo Step 5 |
| State stays not healthy and conditions mention IstioCNI | Step 6 is not healthy yet. Fix that first |

---

### Step 8. Connect the control plane to monitoring

**Objective.** Tell the mesh to produce Prometheus metrics, and tell OpenShift monitoring to collect them from the control plane namespace.

**What it is.** Three small resources, all from the Red Hat procedure ([Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only)):

| Resource | Job |
|---|---|
| `Telemetry` named `enable-prometheus-metrics` | Placed in the control plane namespace, it applies to the whole mesh and makes the proxies produce metrics for Prometheus |
| `ServiceMonitor` named `istiod-monitor` | Collects the control plane's own metrics |
| `PodMonitor` named `istio-proxies-monitor` | Collects metrics from every Istio proxy in the namespace where it is created |

**Why we do it.** The proxies already see every request. These resources turn that knowledge into metrics such as `istio_requests_total`, which is what Kiali draws. A setting that would do the monitor part automatically exists in 3.5 but is Technology Preview, so this guide uses the supported manual resources.

**New terms.**

- Metric: a numeric measurement with labels, for example "requests from productpage to reviews, response code 200".
- Relabeling: rules inside a monitor that rewrite labels while collecting. Here they add `mesh_id="partner-mesh"` so the metrics of this mesh can be told apart from any other mesh on the cluster.

**Actions.**

```bash
oc apply -f manifests/platform/04-monitoring-control-plane.yaml
```

```yaml
apiVersion: telemetry.istio.io/v1
kind: Telemetry
metadata:
  name: enable-prometheus-metrics
  namespace: partner-mesh-system
spec:
  metrics:
    - providers:
        - name: prometheus
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: istiod-monitor
  namespace: partner-mesh-system
spec:
  targetLabels:
    - app
  selector:
    matchLabels:
      istio: pilot
  endpoints:
    - port: http-monitoring
      interval: 30s
      relabelings:
        - action: replace
          replacement: partner-mesh
          targetLabel: mesh_id
---
apiVersion: monitoring.coreos.com/v1
kind: PodMonitor
metadata:
  name: istio-proxies-monitor
  namespace: partner-mesh-system
spec:
  selector:
    matchExpressions:
      - key: istio-prometheus-ignore
        operator: DoesNotExist
  podMetricsEndpoints:
    - path: /stats/prometheus
      interval: 30s
      relabelings:
        - action: keep
          sourceLabels: [__meta_kubernetes_pod_container_name]
          regex: "istio-proxy"
        - action: keep
          sourceLabels: [__meta_kubernetes_pod_annotationpresent_prometheus_io_scrape]
        - action: replace
          regex: '(\d+);(([A-Fa-f0-9]{1,4}::?){1,7}[A-Fa-f0-9]{1,4})'
          replacement: '[$2]:$1'
          sourceLabels: [__meta_kubernetes_pod_annotation_prometheus_io_port, __meta_kubernetes_pod_ip]
          targetLabel: __address__
        - action: replace
          regex: '(\d+);((([0-9]+?)(\.|$)){4})'
          replacement: '$2:$1'
          sourceLabels: [__meta_kubernetes_pod_annotation_prometheus_io_port, __meta_kubernetes_pod_ip]
          targetLabel: __address__
        # Set the "app" label from "app.kubernetes.io/name", or fall back to "app"
        - sourceLabels: ["__meta_kubernetes_pod_label_app_kubernetes_io_name", "__meta_kubernetes_pod_label_app"]
          separator: ";"
          targetLabel: "app"
          action: replace
          regex: "(.+);.*|.*;(.+)"
          replacement: "${1}${2}"
        # Set the "version" label from "app.kubernetes.io/version", or fall back to "version"
        - sourceLabels: ["__meta_kubernetes_pod_label_app_kubernetes_io_version", "__meta_kubernetes_pod_label_version"]
          separator: ";"
          targetLabel: "version"
          action: replace
          regex: "(.+);.*|.*;(.+)"
          replacement: "${1}${2}"
        - sourceLabels: [__meta_kubernetes_namespace]
          action: replace
          targetLabel: namespace
        - action: replace
          replacement: "partner-mesh"
          targetLabel: mesh_id
```

**What the fields mean.** In the `PodMonitor`, the first two `keep` rules select only containers named `istio-proxy` in pods that announce metrics. The two `__address__` rules build the address to collect from (one for IPv6, one for IPv4). The `app` and `version` rules copy the pod labels that Kiali uses to group workloads. The last rule sets the mesh identifier. The expressions are written for a YAML file; the documentation shows a variant with extra backslashes that is only needed when you paste the resource into a shell here-document.

**Check.**

```bash
oc get telemetries.telemetry.istio.io,servicemonitors.monitoring.coreos.com,podmonitors.monitoring.coreos.com -n partner-mesh-system
```

Expected: the three resources by name. Real metrics are checked in Step 16, once there is traffic.

**If it does not work.** An error `no matches for kind "ServiceMonitor"` would mean the monitoring resource types are missing, which does not happen on a standard OpenShift cluster. Re-check Step 4.

---

### Step 9. Deploy Bookinfo into the mesh

**Objective.** Run the sample application in `partner-bookinfo` and see the proxy appear in every pod.

**What it is.** Bookinfo is the sample application that the Service Mesh documentation uses throughout ([Example application used throughout this documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_bookinfo_application)). It shows one page about a book, built from four services:

| Service | Role | Versions |
|---|---|---|
| `productpage` | The web page. Calls `details` and `reviews` | v1 |
| `details` | Book information | v1 |
| `reviews` | Reader reviews. Versions 2 and 3 also call `ratings` | v1 shows no stars, v2 black stars, v3 red stars |
| `ratings` | Star ratings | v1 |

**Why we do it.** The three `reviews` versions make routing visible to a non-technical audience: the stars change colour. And because the services are written in different languages, the demo proves that the mesh does not care what the application is written in.

**New terms.**

- Sidecar injection: when a pod is created in a namespace labelled `istio.io/rev=partner-mesh`, the control plane adds a container named `istio-proxy` to it. Injection happens only at pod creation, so pods that existed before the label need a restart.
- Service account: the identity a pod runs as. Bookinfo gives each service its own (for example `bookinfo-productpage`). The mesh builds the cryptographic identity of a workload from it, which Scenario 5 relies on.

**Actions.** The file is the one the Red Hat documentation applies, bundled in the kit so the demo does not depend on GitHub. It contains no namespace, so the `-n` is essential.

```bash
oc apply -n partner-bookinfo -f manifests/platform/05-bookinfo.yaml
for d in details-v1 ratings-v1 reviews-v1 reviews-v2 reviews-v3 productpage-v1; do
  oc rollout status "deployment/${d}" -n partner-bookinfo --timeout=300s
done
```

**Check.**

```bash
oc get pods -n partner-bookinfo
oc get pods -n partner-bookinfo -o custom-columns='POD:.metadata.name,INIT:.spec.initContainers[*].name,CONTAINERS:.spec.containers[*].name'
oc exec deployment/ratings-v1 -n partner-bookinfo -c ratings -- curl -sS productpage:9080/productpage | grep -o '<title>.*</title>'
```

Expected:

- six pods, each `2/2 Running`. The second container is the proxy
- `istio-proxy` listed for every pod, either in the `CONTAINERS` column or in the `INIT` column. Both are correct: newer versions run the proxy as a so-called native sidecar, which Kubernetes lists among the init containers
- the last command, taken from the documentation, calls the page from inside the mesh and prints `<title>Simple Bookstore App</title>`

**If it does not work.**

| Symptom | Fix |
|---|---|
| Pods are `1/1` and have no `istio-proxy` | Injection did not happen. Check the labels with `oc get namespace partner-bookinfo --show-labels` (needs `istio.io/rev=partner-mesh` and `partner-mesh=enabled`, and must not have `istio-injection`). Check that istiod is running (Step 7). Then `oc rollout restart deployment -n partner-bookinfo` |
| `ImagePullBackOff` | The cluster cannot pull from `quay.io`. `oc describe pod <name> -n partner-bookinfo` shows the exact error. That is a lab connectivity problem |
| Pods stay in `Init` or crash at start | `oc get pods -n istio-cni`: the CNI pod on that node must be running (Step 6) |
| The title check prints nothing | Give the pods another 30 seconds and repeat |

---

### Step 10. Connect the application namespace to monitoring

**Objective.** Collect proxy metrics from `partner-bookinfo` as well.

**What it is.** The same `PodMonitor` as in Step 8, created again in the application namespace.

**Why we do it.** OpenShift monitoring ignores the `namespaceSelector` of a monitor, so one `PodMonitor` cannot cover other namespaces. The documentation therefore says to apply it in every mesh namespace, including the control plane namespace ([Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only)). If you forget it, Kiali shows the services but no traffic between them.

**Actions.**

```bash
oc apply -f manifests/platform/06-monitoring-bookinfo.yaml
```

**Check.**

```bash
oc get podmonitors.monitoring.coreos.com -n partner-bookinfo
```

Expected: `istio-proxies-monitor`.

---

### Step 11. Install the ingress gateway

**Objective.** Create the front door of the mesh: a standalone Envoy proxy that receives traffic from outside.

**What it is.** A gateway is an Envoy proxy that runs on its own, not next to an application. In Service Mesh 3 the Operator does not create gateways for you. You create an ordinary Deployment with a placeholder container, and the control plane completes it. This is called gateway injection ([Install gateway infrastructure](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_gateways)).

**Why we do it.** Traffic that enters through a gateway is under mesh control from the first hop: it gets routing rules, metrics and mutual TLS towards the services. Traffic that goes straight from the OpenShift router to an application pod does not. The documentation tells you to install the gateway and the control plane in different namespaces. Here the gateway lives in the application namespace, which makes it a dedicated gateway for that application.

**New terms.**

- Gateway injection: the control plane replaces the placeholder image `auto` with the real proxy image and adds the gateway configuration, in the same way it injects sidecars.
- Role and RoleBinding: Kubernetes permissions. Here they allow the gateway's service account to read secrets in its namespace, which is how a gateway loads TLS certificates.
- Sysctl: a kernel setting for the pod. `net.ipv4.ip_unprivileged_port_start: "0"` lets the proxy listen on low ports without extra privileges.

**Actions.**

```bash
oc apply -f manifests/platform/07-ingress-gateway.yaml
oc rollout status deployment/partner-ingressgateway -n partner-bookinfo --timeout=300s
```

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: partner-ingressgateway
  namespace: partner-bookinfo
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: partner-ingressgateway-secret-reader
  namespace: partner-bookinfo
rules:
  - apiGroups: [""]
    resources: ["secrets"]
    verbs: ["get", "watch", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: partner-ingressgateway-secret-reader
  namespace: partner-bookinfo
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: partner-ingressgateway-secret-reader
subjects:
  - kind: ServiceAccount
    name: partner-ingressgateway
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: partner-ingressgateway
  namespace: partner-bookinfo
  labels:
    app: partner-ingressgateway
spec:
  replicas: 1
  selector:
    matchLabels:
      istio: partner-ingressgateway
  template:
    metadata:
      annotations:
        inject.istio.io/templates: gateway
      labels:
        app: partner-ingressgateway
        istio: partner-ingressgateway
        istio.io/rev: partner-mesh
    spec:
      serviceAccountName: partner-ingressgateway
      securityContext:
        sysctls:
          - name: net.ipv4.ip_unprivileged_port_start
            value: "0"
      containers:
        - name: istio-proxy
          image: auto
          securityContext:
            capabilities:
              drop:
                - ALL
            allowPrivilegeEscalation: false
            privileged: false
            readOnlyRootFilesystem: true
            runAsNonRoot: true
          ports:
            - containerPort: 15090
              protocol: TCP
              name: http-envoy-prom
          resources:
            limits:
              cpu: 2000m
              memory: 1024Mi
            requests:
              cpu: 100m
              memory: 128Mi
---
apiVersion: v1
kind: Service
metadata:
  name: partner-ingressgateway
  namespace: partner-bookinfo
  labels:
    app: partner-ingressgateway
spec:
  type: ClusterIP
  selector:
    istio: partner-ingressgateway
  ports:
    - name: status-port
      port: 15021
      protocol: TCP
      targetPort: 15021
    - name: http2
      port: 80
      protocol: TCP
      targetPort: 8080
```

**What the fields mean.**

| Field | Meaning |
|---|---|
| Annotation `inject.istio.io/templates: gateway` | Use the gateway template instead of the sidecar template |
| Label `istio: partner-ingressgateway` | A unique label. The `Gateway` resource in Step 12 selects the proxy by it |
| Label `istio.io/rev: partner-mesh` | Inject from the `partner-mesh` control plane. The documentation requires this label instead of `sidecar.istio.io/inject: "true"` whenever the `Istio` resource is not named `default` |
| `image: auto` | Placeholder that the control plane replaces |
| Container `securityContext` | The proxy runs without privileges, as non-root, with a read-only file system |
| Service ports | `http2` (80 to container port 8080) carries the traffic; `status-port` (15021) is the proxy health port |
| Service `type: ClusterIP` | Internal only. Step 13 publishes it through a Route |

**Check.**

```bash
oc get pods -n partner-bookinfo -l istio=partner-ingressgateway
oc get pods -n partner-bookinfo -l istio=partner-ingressgateway -o jsonpath='{.items[0].spec.containers[0].image}{"\n"}'
oc get endpointslices.discovery.k8s.io -n partner-bookinfo -l kubernetes.io/service-name=partner-ingressgateway
```

Expected: one pod `1/1 Running`; an image reference to a Red Hat proxy image (anything except the word `auto`); and one endpoint address listed for the Service. The documentation uses `oc get endpoints` for the last check. That still works on OpenShift 4.20 but prints a deprecation warning, so the newer EndpointSlice form is used here.

**If it does not work.**

| Symptom | Fix |
|---|---|
| Pod in `ErrImagePull` or `ImagePullBackOff` for image `auto` | Injection did not happen. Check the pod labels (`oc get pods -n partner-bookinfo -l istio=partner-ingressgateway --show-labels` must include `istio.io/rev=partner-mesh`) and that istiod is running, then `oc rollout restart deployment/partner-ingressgateway -n partner-bookinfo` |
| No endpoint address | The Service selector and the pod label differ. Use the file as delivered |
| Pod rejected because of the sysctl | The lab uses a custom security policy. `oc get events -n partner-bookinfo --sort-by=.lastTimestamp` shows the message. Remove the four `securityContext`/`sysctls` lines at pod level and apply again; the demo listens on port 8080 and does not need the setting |

---

### Step 12. Tell the gateway where to send traffic

**Objective.** Configure the gateway to accept HTTP and to forward the Bookinfo URLs to `productpage`.

**What it is.** Two Istio resources that always work as a pair at the edge:

- A `Gateway` resource describes the listening side: which port, which protocol, which host names. It is only configuration. The proxy you deployed in Step 11 is the thing that listens.
- A `VirtualService` bound to that `Gateway` describes the forwarding side: which URL paths go to which service.

**Why we do it.** A freshly injected gateway accepts nothing. This step is also the first time you see the pattern that every later scenario repeats: write a small rule, apply it, and the control plane pushes it to the proxies within seconds.

**New terms.**

- Host: the service name a rule applies to. `productpage` is short for `productpage.partner-bookinfo.svc.cluster.local`.
- Match: the conditions under which a rule applies, here URL paths.

**Actions.**

```bash
oc apply -f manifests/platform/08-bookinfo-gateway-routing.yaml
```

```yaml
apiVersion: networking.istio.io/v1
kind: Gateway
metadata:
  name: partner-bookinfo-gateway
  namespace: partner-bookinfo
spec:
  selector:
    istio: partner-ingressgateway
  servers:
    - port:
        number: 8080
        name: http
        protocol: HTTP
      hosts:
        - "*"
---
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: bookinfo
  namespace: partner-bookinfo
spec:
  hosts:
    - "*"
  gateways:
    - partner-bookinfo-gateway
  http:
    - match:
        - uri:
            exact: /productpage
        - uri:
            prefix: /static
        - uri:
            exact: /login
        - uri:
            exact: /logout
        - uri:
            prefix: /api/v1/products
      route:
        - destination:
            host: productpage
            port:
              number: 9080
```

**What the fields mean.** `selector` chooses the proxy pods by their `istio` label. Port `8080` is the container port that the gateway Service maps from port 80. `hosts: "*"` accepts any host name, which is convenient in a lab where the Route host name is generated. In the `VirtualService`, `gateways` binds the rule to the gateway, `match` lists the page, its static files, login, logout and the product API, and `route` names the destination service and port.

**Check.**

```bash
oc get gateways.networking.istio.io,virtualservices.networking.istio.io -n partner-bookinfo
oc exec deployment/ratings-v1 -n partner-bookinfo -c ratings -- curl -sS -o /dev/null -w '%{http_code}\n' http://partner-ingressgateway.partner-bookinfo.svc.cluster.local/productpage
```

Expected: `partner-bookinfo-gateway` and `bookinfo` are listed, and the second command prints `200` (the page fetched through the gateway from inside the cluster).

Always type the full resource name `gateways.networking.istio.io`. OpenShift 4.20 also has the Kubernetes Gateway API, which owns a different resource that is also called `gateway`, so the short form can show you the wrong, empty list.

**If it does not work.**

| Symptom | Fix |
|---|---|
| `404` | The gateway answers, but no route matches. Check that the `VirtualService` field `gateways` names `partner-bookinfo-gateway` exactly |
| `000` or connection refused | The proxy has no listener. The `Gateway` selector does not match the pod label, or the port is not 8080 |
| `503` | The gateway cannot reach `productpage`. Check that its pod is `2/2 Running` |

---

### Step 13. Publish the gateway with a Route

**Objective.** Give the application an HTTPS address that a browser outside the cluster can open.

**What it is.** A Route is the OpenShift way to publish a service on an external host name through the OpenShift router. Using a Route to expose a mesh gateway is one of the two documented options; the other is a load balancer service ([Control traffic entering and leaving the mesh](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_about_configuring_a_gateway_to_accept_ingress_traffic_2)).

**Why we do it.** Lab clusters already have a working router with a wildcard DNS name and certificate, so a Route gives you a trusted HTTPS URL with no extra infrastructure.

**New terms.**

- Edge termination: the router decrypts HTTPS and forwards plain HTTP to the gateway. Inside the mesh the traffic is encrypted again with mutual TLS.
- `insecureEdgeTerminationPolicy: Redirect`: anyone who types `http://` is redirected to `https://`.

**Actions.**

```bash
oc apply -f manifests/platform/09-route.yaml
```

```yaml
apiVersion: route.openshift.io/v1
kind: Route
metadata:
  name: partner-bookinfo
  namespace: partner-bookinfo
spec:
  to:
    kind: Service
    name: partner-ingressgateway
    weight: 100
  port:
    targetPort: http2
  tls:
    termination: edge
    insecureEdgeTerminationPolicy: Redirect
  wildcardPolicy: None
```

**What the fields mean.** `to` names the gateway Service. `targetPort: http2` selects its port by name. No `host` is given, so OpenShift generates one from the route name, the namespace and the cluster's application domain.

**Check.**

```bash
HOST="$(oc get route partner-bookinfo -n partner-bookinfo -o jsonpath='{.spec.host}')"
echo "https://${HOST}/productpage"
curl -k -s -o /dev/null -w '%{http_code}\n' "https://${HOST}/productpage"
```

Expected: a URL and the code `200`. Open the URL in a browser and refresh five or six times. The review section alternates between no stars, black stars and red stars, because without any rule the mesh spreads requests evenly over all three versions of `reviews`. That is your starting state for the demo.

**If it does not work.**

| Symptom | Fix |
|---|---|
| Empty host name | `oc describe route partner-bookinfo -n partner-bookinfo`. If the route is not admitted, the reason is shown there |
| Browser says "Application is not available" | The router has no backend. Check the endpoint from Step 11 and that `targetPort` is `http2` |
| `curl` cannot resolve the host from your laptop | Your network may block the lab domain. Use the browser on the same machine you use for the console |

---

### Step 14. Start the clients outside the mesh

**Objective.** Run two small helper pods in a namespace that is not part of the mesh.

**What it is.**

| Pod | Job |
|---|---|
| `traffic-generator` | Requests the product page through the ingress gateway once per second and logs the HTTP code |
| `plain-client` | Sits idle with `curl` available. You use it in Scenario 4 to prove what a non-mesh workload can and cannot do |

Both use the Red Hat Universal Base Image 9 minimal image and run under the normal restricted security settings.

**Why we do it.** Kiali draws the graph from recent metrics, so an idle application shows an empty graph. A steady request per second keeps the picture alive for the whole session without you refreshing a browser. And you need a client that is deliberately outside the mesh to make the mutual TLS scenario convincing.

**New terms.** `sidecar.istio.io/inject: "false"`: a pod label that opts a pod out of injection. The namespace is not labelled for injection anyway; the label is a second safeguard.

**Actions.**

```bash
oc apply -f manifests/platform/11-outside-clients.yaml
oc rollout status deployment/plain-client -n partner-mesh-outside --timeout=300s
oc rollout status deployment/traffic-generator -n partner-mesh-outside --timeout=300s
```

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: plain-client
  namespace: partner-mesh-outside
  labels:
    app: plain-client
spec:
  replicas: 1
  selector:
    matchLabels:
      app: plain-client
  template:
    metadata:
      labels:
        app: plain-client
        sidecar.istio.io/inject: "false"
    spec:
      terminationGracePeriodSeconds: 5
      containers:
        - name: client
          image: registry.access.redhat.com/ubi9/ubi-minimal:latest
          command: ["/bin/sh", "-c", "while true; do sleep 3600; done"]
          securityContext:
            allowPrivilegeEscalation: false
            runAsNonRoot: true
            capabilities:
              drop:
                - ALL
            seccompProfile:
              type: RuntimeDefault
          resources:
            requests:
              cpu: 10m
              memory: 32Mi
            limits:
              cpu: 200m
              memory: 128Mi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: traffic-generator
  namespace: partner-mesh-outside
  labels:
    app: traffic-generator
spec:
  replicas: 1
  selector:
    matchLabels:
      app: traffic-generator
  template:
    metadata:
      labels:
        app: traffic-generator
        sidecar.istio.io/inject: "false"
    spec:
      terminationGracePeriodSeconds: 5
      containers:
        - name: generator
          image: registry.access.redhat.com/ubi9/ubi-minimal:latest
          command:
            - /bin/sh
            - -c
            - |
              URL="http://partner-ingressgateway.partner-bookinfo.svc.cluster.local/productpage"
              while true; do
                CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$URL")
                echo "$(date -u +%H:%M:%S) GET /productpage via ingress gateway -> HTTP ${CODE}"
                sleep 1
              done
          securityContext:
            allowPrivilegeEscalation: false
            runAsNonRoot: true
            capabilities:
              drop:
                - ALL
            seccompProfile:
              type: RuntimeDefault
          resources:
            requests:
              cpu: 10m
              memory: 32Mi
            limits:
              cpu: 200m
              memory: 128Mi
```

**Check.**

```bash
oc get pods -n partner-mesh-outside
oc logs deployment/traffic-generator -n partner-mesh-outside --tail=5
oc exec deployment/plain-client -n partner-mesh-outside -- curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 http://productpage.partner-bookinfo.svc.cluster.local:9080/productpage
```

Expected: two pods `1/1 Running` (one container each, so no sidecar); log lines ending in `HTTP 200`; and `200` from the last command. Remember that last result: a pod outside the mesh can currently call `productpage` directly in plain text. Scenario 4 changes that.

**If it does not work.**

| Symptom | Fix |
|---|---|
| Generator logs show `HTTP 000` | The gateway Service is not reachable. Repeat the checks of Steps 11 and 12 |
| `ImagePullBackOff` | The cluster cannot pull from `registry.access.redhat.com`. Lab connectivity problem |

---

### Step 15. Deploy Kiali

**Objective.** Deploy a Kiali console that belongs to your mesh only and reads its metrics from OpenShift monitoring.

**What it is.** Two resources ([Visualize mesh traffic with Kiali](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_kiali_about)):

- a `ClusterRoleBinding` that gives the Kiali service account the role `cluster-monitoring-view`, which is the permission to query OpenShift monitoring
- a `Kiali` resource that asks the Kiali Operator to deploy the server

**Why we do it.** Kiali turns raw metrics into the picture partners remember. It is deployed last because the Operator works out which namespaces Kiali may see at the moment it processes the resource, from the label `partner-mesh=enabled`. Those namespaces exist and are labelled by now.

**New terms.**

- Thanos Querier: the single query address of OpenShift monitoring. Kiali asks it for metrics using its own service account token.
- OAuth: Kiali uses the OpenShift login. You sign in with the same user as in the console. This is the only authentication strategy Red Hat supports for Kiali ([Evaluate platform compatibility](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/plan-ossm_supported_platforms_configurations)).

**Actions.**

```bash
oc apply --dry-run=server -f manifests/platform/10-kiali.yaml
oc apply -f manifests/platform/10-kiali.yaml
```

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: partner-kiali-monitoring-rbac
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-monitoring-view
subjects:
  - kind: ServiceAccount
    name: partner-kiali-service-account
    namespace: partner-mesh-system
---
apiVersion: kiali.io/v1alpha1
kind: Kiali
metadata:
  name: partner-kiali
  namespace: partner-mesh-system
spec:
  version: default
  installation_tag: "Partner Mesh Demo"
  auth:
    strategy: openshift
  deployment:
    instance_name: partner-kiali
    cluster_wide_access: false
    discovery_selectors:
      default:
        - matchLabels:
            partner-mesh: enabled
  external_services:
    prometheus:
      auth:
        type: bearer
        use_kiali_token: true
      thanos_proxy:
        enabled: true
      url: https://thanos-querier.openshift-monitoring.svc.cluster.local:9091
```

The Operator needs one to three minutes. This loop waits until it has created the deployment, then waits for the rollout (press Ctrl+C if it runs longer than five minutes, and see the table below):

```bash
until oc get deployment partner-kiali -n partner-mesh-system >/dev/null 2>&1; do
  echo "waiting for the Kiali Operator to create the deployment"; sleep 10
done
oc rollout status deployment/partner-kiali -n partner-mesh-system --timeout=300s
```

**What the fields mean.**

| Field | Meaning |
|---|---|
| `deployment.instance_name: partner-kiali` | Prefix for everything the Operator creates: deployment and route `partner-kiali`, service account `partner-kiali-service-account`. A unique name avoids any clash with a Kiali the lab may already run. It cannot be changed after creation |
| `deployment.cluster_wide_access: false` | Kiali gets permissions only in selected namespaces instead of the whole cluster |
| `deployment.discovery_selectors.default` | The selected namespaces: those labelled `partner-mesh=enabled` |
| `auth.strategy: openshift` | Log in with OpenShift users |
| `external_services.prometheus` | Query metrics through the Thanos Querier, authenticating with Kiali's own token |
| `version: default` | Let the Operator choose the Kiali version that matches it |

The `ClusterRoleBinding` names the service account `partner-kiali-service-account` in `partner-mesh-system`. That name follows from `instance_name`, so the two must stay in step.

**Check.**

```bash
oc get pods -n partner-mesh-system
echo "https://$(oc get route partner-kiali -n partner-mesh-system -o jsonpath='{.spec.host}')"
```

Expected: a `partner-kiali-...` pod `1/1 Running` next to istiod, and the Kiali URL. Open it, choose **Log In With OpenShift**, sign in with the lab admin user, and allow the requested permissions. Go to **Traffic Graph**, select the namespace `partner-bookinfo`, and set the time range to the last 5 minutes. After a few minutes of traffic you see the gateway, `productpage`, `details`, the three `reviews` versions and `ratings`, connected by edges.

**If it does not work.**

| Symptom | Fix |
|---|---|
| No deployment after five minutes | `oc get kialis.kiali.io partner-kiali -n partner-mesh-system -o jsonpath='{range .status.conditions[*]}{.type}={.status} {.message}{"\n"}{end}'` shows what the Operator reports. Also `oc logs deployment/kiali-operator -n openshift-operators --tail=50` |
| Kiali opens, namespace `partner-bookinfo` is missing | The namespace was labelled after Kiali was created. Trigger a new reconcile: `oc annotate kialis.kiali.io partner-kiali -n partner-mesh-system demo/refresh="$(date +%s)" --overwrite` and wait two minutes |
| Graph is empty | Wait five minutes first. Then check, in order: generator logs show `HTTP 200` (Step 14); `PodMonitor` exists in both namespaces (Steps 8 and 10); user-workload monitoring pods are running (Step 4); the `ClusterRoleBinding` names the right service account |
| Login loops or shows an OAuth error | Use a private browser window. If it persists, delete and re-create the `Kiali` resource; the Operator re-creates the OAuth client |
| Kiali reports that it cannot reach Prometheus | The `ClusterRoleBinding` is missing or names the wrong service account. Re-apply file 10 |

---

### Step 16. Readiness check and dress rehearsal

**Objective.** Prove that the whole environment works, then run every scenario once before any audience sees it.

**Why we do it.** This guide was validated outside a lab (section 1.3). The rehearsal is where you confirm it in yours. It also gives you the timings and the look of each screen in your own environment.

**Actions.**

1. Run the readiness script:

```bash
bash scripts/10-check-ready.sh
```

Expected: `RESULT: READY`. Every `STOP` line names the step to revisit.

2. Confirm metrics in the OpenShift console. Go to **Observe**, then **Metrics**, enter the query below and click **Run queries**. It can take a few minutes after the first traffic before results appear.

```text
sum by (destination_workload, response_code) (rate(istio_requests_total{mesh_id="partner-mesh"}[5m]))
```

Expected: one line per workload, mostly with `response_code="200"`.

3. Work through section 6 from Scenario 1 to Scenario 5 (and 6 if you plan to show it), exactly as written, and note anything that looks different in your lab.

4. Reset and re-check:

```bash
bash scripts/20-reset-demo.sh
bash scripts/10-check-ready.sh
```

5. Fill in the acceptance record in section 9.

---

## 6. Delivering the demo

### 6.1 Format

The live demo is shown mainly in the browser: the OpenShift console, Kiali and the Bookinfo page. The terminal is used only for short, prepared commands, because applying one small file and watching the picture change is the message. Operators are installed beforehand; do not install anything in front of the audience.

| Scenario | Message | Time |
|---|---|---|
| Opening | What a mesh is, in one minute | 2 min |
| 1. See the mesh | Visibility without instrumenting the application | 5 min |
| 2. Control routing | Traffic follows rules, not chance | 3 min |
| 3. Canary release and rollback | Release with a safety net | 4 min |
| 4. Strict mutual TLS | Encrypted and authenticated by policy | 4 min |
| 5. Authorization policy | Only named identities may call a service | 4 min |
| 6. Timeout (optional) | A slow dependency no longer stalls the page | 4 min |
| Close | What changed, and what did not | 2 min |

### 6.2 Fifteen minutes before you start

```bash
cd ossm-partner-demo
bash scripts/20-reset-demo.sh
bash scripts/10-check-ready.sh
HOST="$(oc get route partner-bookinfo -n partner-bookinfo -o jsonpath='{.spec.host}')"
echo "https://${HOST}/productpage"
```

Then prepare the screen:

1. Browser tab 1: the Bookinfo page from the URL above.
2. Browser tab 2: Kiali, **Traffic Graph**, namespace `partner-bookinfo`. Choose the graph type **Versioned app graph**, time range **Last 1m** and a refresh interval of 10 or 15 seconds. In the **Display** menu switch on **Traffic Distribution**, **Traffic Animation** and **Security**.
3. Browser tab 3: the OpenShift console, **Workloads**, **Pods**, project `partner-bookinfo`.
4. One terminal in the `ossm-partner-demo` folder, font enlarged, with `HOST` set as above.

Kiali draws from the last minute of metrics, so every change needs up to a minute to show fully in the graph. The Bookinfo page and the terminal show changes within a few seconds. Use the page first, then turn to Kiali.

### 6.3 Opening (2 minutes)

Say, in your own words: "This is an ordinary application made of several services. We are not going to change its code or its container images at any point. Everything you will see is done by the platform, by placing a small proxy next to each service and steering those proxies from one place."

### Scenario 1. See the mesh

**Message.** You get a live map of your services and their health without adding anything to the application.

**Show.**

1. Tab 1: refresh the page a few times. Point out that the stars change between none, black and red: three versions of the `reviews` service are running at once and traffic is spread across them.
2. Tab 3: click the `productpage-v1-...` pod. Under **Containers** (or **Init containers** for a native sidecar) show `istio-proxy`. "This is the sidecar. Nobody on the application team added it; the mesh injected it when the pod started."
3. Console, **Ecosystem**, **Installed Operators**, **Red Hat OpenShift Service Mesh 3 Operator**, tab **Istio**: show `partner-mesh` with status **Healthy**. "This one resource is our control plane."
4. Tab 2 (Kiali): walk the graph from left to right: gateway, `productpage`, then `details` and the three `reviews` versions, two of which call `ratings`. Click the edge into `reviews` and show request rate and response codes in the side panel. Point at the lock icons: traffic between the proxies is already encrypted with mutual TLS, automatically.

**Why it matters.** This map is built from real traffic, so it is never out of date, and it works the same for services in any language.

### Scenario 2. Control routing

**Message.** Where traffic goes becomes a declared rule.

**Explain first.** Two resources work together. The `DestinationRule` gives names (subsets `v1`, `v2`, `v3`) to the groups of `reviews` pods. The `VirtualService` then says what share of traffic each named group receives. This is the pattern from the product documentation ([Configure traffic routing](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_configure_traffic_routing)).

**Do.**

```bash
oc apply -f manifests/demo/20-reviews-destinationrule.yaml -f manifests/demo/21-reviews-v1.yaml
```

```yaml
apiVersion: networking.istio.io/v1
kind: DestinationRule
metadata:
  name: reviews
  namespace: partner-bookinfo
spec:
  host: reviews
  subsets:
    - name: v1
      labels:
        version: v1
    - name: v2
      labels:
        version: v2
    - name: v3
      labels:
        version: v3
```

```yaml
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: reviews
  namespace: partner-bookinfo
spec:
  hosts:
    - reviews
  http:
    - route:
        - destination:
            host: reviews
            subset: v1
          weight: 100
```

**Prove.** Refresh tab 1 several times: the stars are gone and stay gone. For a number, run:

```bash
for i in $(seq 1 20); do curl -k -s "https://${HOST}/productpage" | grep -om1 'reviews-v[123]'; done | sort | uniq -c
```

Expected: `20 reviews-v1`. In Kiali, within about a minute the edges to `v2` and `v3` lose their traffic and turn grey.

**If it does not match.** Wait ten seconds and repeat; the rule takes a moment to reach every proxy. If versions still mix, check `oc get virtualservices.networking.istio.io,destinationrules.networking.istio.io -n partner-bookinfo` for both `reviews` entries.

### Scenario 3. Canary release and rollback

**Message.** Try a new version on a fraction of real traffic, and step back in seconds if you do not like what you see.

**Do.**

```bash
oc apply -f manifests/demo/22-reviews-canary-80-20.yaml
```

```yaml
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: reviews
  namespace: partner-bookinfo
spec:
  hosts:
    - reviews
  http:
    - route:
        - destination:
            host: reviews
            subset: v1
          weight: 80
        - destination:
            host: reviews
            subset: v3
          weight: 20
```

**Prove.** Refresh tab 1: mostly no stars, now and then red stars. Run the counting loop from Scenario 2 again. Expected: about 16 lines `reviews-v1` and about 4 `reviews-v3`. It is a random split, so 14 and 6 or 18 and 2 are normal for only 20 requests. In Kiali, the edge labels into `reviews` settle near 80 percent and 20 percent.

**Roll back.** "Suppose version 3 showed errors." Re-apply the stable rule:

```bash
oc apply -f manifests/demo/21-reviews-v1.yaml
```

Refresh the page: red stars are gone again. No pods were restarted and nothing was redeployed.

**Why it matters.** The release decision moves from "deploy and hope" to "shift, observe, decide". The same mechanism supports going to 50 and then 100 percent.

### Scenario 4. Strict mutual TLS

**Message.** Inside the mesh, encryption with verified identities can be made mandatory with one small policy.

**Explain first.** By default the mesh is in `PERMISSIVE` mode: proxies talk mutual TLS to each other automatically, and still accept plain text from workloads that are not in the mesh. That default makes adoption painless. `STRICT` mode rejects plain text and requires mutual TLS for all incoming requests ([Authenticate services with mutual TLS](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_about_mtls)).

**Before.** From the pod outside the mesh, call `productpage` directly:

```bash
oc exec deployment/plain-client -n partner-mesh-outside -- curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 http://productpage.partner-bookinfo.svc.cluster.local:9080/productpage
```

Expected: `200`. "Any pod in the cluster can reach this service in plain text today."

**Do.**

```bash
oc apply -f manifests/demo/23-mtls-strict.yaml
```

```yaml
apiVersion: security.istio.io/v1
kind: PeerAuthentication
metadata:
  name: default
  namespace: partner-bookinfo
spec:
  mtls:
    mode: STRICT
```

A `PeerAuthentication` named `default` in a namespace applies to every workload in that namespace.

**After.** Wait five seconds, then repeat the same `oc exec` command. Expected: `000`, followed by `command terminated with exit code 56`. The connection was reset because the client offered no mesh certificate. That error is the proof, so say so before you run it.

Then show what still works: refresh tab 1 (the page loads), and

```bash
oc logs deployment/traffic-generator -n partner-mesh-outside --tail=3
```

still shows `HTTP 200`. Users come in through the ingress gateway, which is part of the mesh and speaks mutual TLS to `productpage`. In Kiali the lock icons remain on every edge.

**Why it matters.** "Encrypted in transit, with verified workload identity" becomes a policy you can show an auditor, not a property you hope each team implemented.

### Scenario 5. Authorization policy

**Message.** Beyond encryption: decide which service may call which, based on identity.

**Explain first.** Every workload in the mesh has an identity derived from its service account, written as `cluster.local/ns/<namespace>/sa/<service account>`. An `AuthorizationPolicy` with action `ALLOW` on a workload means: allow what the rules describe and refuse everything else ([Control service access with authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_configure_authorization_policies)).

**Before.** `ratings` has no business calling `details`, but today it can:

```bash
oc exec deployment/ratings-v1 -n partner-bookinfo -c ratings -- curl -s -o /dev/null -w '%{http_code}\n' http://details:9080/details/0
```

Expected: `200`.

**Do.**

```bash
oc apply -f manifests/demo/24-details-authz.yaml
```

```yaml
apiVersion: security.istio.io/v1
kind: AuthorizationPolicy
metadata:
  name: details-allow-productpage
  namespace: partner-bookinfo
spec:
  selector:
    matchLabels:
      app: details
  action: ALLOW
  rules:
    - from:
        - source:
            principals:
              - cluster.local/ns/partner-bookinfo/sa/bookinfo-productpage
      to:
        - operation:
            methods: ["GET"]
```

**After.** Wait five seconds, then:

```bash
oc exec deployment/ratings-v1 -n partner-bookinfo -c ratings -- curl -s -o /dev/null -w '%{http_code}\n' http://details:9080/details/0
oc exec deployment/ratings-v1 -n partner-bookinfo -c ratings -- curl -s http://details:9080/details/0
```

Expected: `403`, and then the text `RBAC: access denied`. Refresh tab 1: the book details are still shown, because `productpage` is the one identity on the allow list.

**Why it matters.** The rule is enforced by the proxy in front of `details`, on a cryptographic identity, not on an IP address that changes with every restart. This is what "zero trust between services" looks like in practice.

**If it does not match.** If `productpage` also loses access (the page shows "Sorry, product details are currently unavailable"), the mesh uses a trust domain other than `cluster.local`. The readiness script checks this. Edit the principal in the file accordingly and apply again.

### Scenario 6 (optional). Timeout on a slow dependency

Show this only if it behaved as described in your rehearsal. The timings below come from how the Bookinfo services are written and have not been measured in a lab.

**Message.** When a dependency is slow, the mesh can cut the wait short so the rest of the page stays responsive.

**Do, part 1: make a dependency slow.** Route all `reviews` traffic to version 2 (which calls `ratings`) and make the mesh add a 2 second delay to every call to `ratings`:

```bash
oc apply -f manifests/demo/25-reviews-v2.yaml -f manifests/demo/26-ratings-delay.yaml
curl -k -s -o /dev/null -w 'HTTP %{http_code} in %{time_total}s\n' "https://${HOST}/productpage"
```

```yaml
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: ratings
  namespace: partner-bookinfo
spec:
  hosts:
    - ratings
  http:
    - fault:
        delay:
          percentage:
            value: 100
          fixedDelay: 2s
      route:
        - destination:
            host: ratings
```

Expected: `HTTP 200` in a little over 2 seconds; the page shows black stars but feels slow. "Nothing is broken, but every user now waits for the slowest service."

**Do, part 2: add a timeout.**

```bash
oc apply -f manifests/demo/27-reviews-v2-timeout.yaml
curl -k -s -o /dev/null -w 'HTTP %{http_code} in %{time_total}s\n' "https://${HOST}/productpage"
```

```yaml
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: reviews
  namespace: partner-bookinfo
spec:
  hosts:
    - reviews
  http:
    - route:
        - destination:
            host: reviews
            subset: v2
          weight: 100
      timeout: 0.5s
```

Expected: `HTTP 200` in roughly 1 second. The page shows the book and its details, and in place of the reviews the message "Sorry, product reviews are currently unavailable for this book." The application tries the reviews call twice and the mesh ends each attempt after half a second.

**Why it matters.** The page degrades instead of hanging, and the limit was set by the platform, uniformly, without a code change. Be clear with the audience that the delay itself was injected by you as a test aid.

### 6.4 Close (2 minutes)

Run the reset so the audience sees how little there is to undo:

```bash
bash scripts/20-reset-demo.sh
```

Then summarise: "The application images never changed. We added visibility, controlled a release, enforced encryption and restricted access, each with a few lines of declarative configuration that can live in Git and be reviewed like any other change."

### 6.5 Questions partners usually ask

| Question | Short answer | Source |
|---|---|---|
| Do applications need code changes? | No. The mesh adds a transparent layer and intercepts traffic between services | [Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview) |
| What does the sidecar cost? | Sidecar mode needs a dedicated proxy per pod and more CPU and memory per pod; ambient mode lowers that with a shared node agent | [Comparison of sidecar and ambient deployment modes](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_sidecar_ambient_deployment_modes_comparison) |
| Is traffic encrypted before we set STRICT? | Between sidecars yes, through automatic mutual TLS. STRICT additionally refuses plain text | [Authenticate services with mutual TLS](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_about_mtls) |
| Can several teams have their own mesh on one cluster? | Yes, in sidecar mode, with unique names and non-overlapping discovery selectors. That is how this demo is built | [Isolate workloads with independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes) |
| Do discovery selectors isolate tenants securely? | No. They scope what the control plane watches and are not a security boundary | [Focus mesh resources on specific namespaces](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_scoping_service_mesh_with_discoveryselectors) |
| Where do the metrics live? | In OpenShift monitoring; Kiali reads them from there | [Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only) |

---

## 7. Reset between sessions

```bash
bash scripts/20-reset-demo.sh
bash scripts/10-check-ready.sh
```

The reset removes only the scenario resources (the two `VirtualService` rules for `reviews` and `ratings`, the `DestinationRule`, the `PeerAuthentication` and the `AuthorizationPolicy`). The mesh, the application, the gateway, the Route and Kiali stay. It can be run as often as you like.

If the lab environment was stopped and started again, wait until all pods are running, then run the readiness script. The traffic generator restarts on its own.

---

## 8. Cleanup

To remove everything this demo created:

```bash
bash scripts/90-cleanup.sh --yes
```

The script deletes, in a safe order: the Kiali instance (while its Operator is still there to tidy up), the `ClusterRoleBinding`, the two application namespaces, the `Istio` resource `partner-mesh`, and finally the control plane namespace. It refuses to delete a namespace that does not carry the demo's own label.

It deliberately keeps the cluster-level items that other workloads on a shared lab may use: both Operators, the `IstioCNI` resource and the monitoring setting.

On a throw-away cluster where you installed those yourself, and only then, you can remove them as well, following the order in the product documentation ([Uninstalling OpenShift Service Mesh](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/html/uninstalling/ossm-uninstalling-openshift-service-mesh)): delete the `IstioCNI` resource, then uninstall the two Operators under **Ecosystem**, **Installed Operators**, then delete the `istio-cni` project.

```bash
oc get istios.sailoperator.io
oc get kialis.kiali.io -A
```

Run these two commands first. Continue only if both return nothing, which proves no other mesh or Kiali depends on the shared items:

```bash
oc delete istiocnis.sailoperator.io default
oc delete namespace istio-cni
```

In most lab situations the simplest cleanup is to let the RHDP environment expire or to delete it from the RHDP page.

---

## 9. Acceptance record

Fill this in during Step 16. It is your evidence that the demo was verified in the environment you will present from.

| Item | Your value or result |
|---|---|
| Date, RHDP catalog item, cluster API URL | |
| OpenShift version (preflight section 2) | |
| Node operating system (preflight section 3); RHEL 10 variant files used: yes or no | |
| Service Mesh Operator version (CSV name) | |
| Kiali Operator version (CSV name) | |
| Istio version (`oc get istios.sailoperator.io`) | |
| Other meshes on the cluster, and their discovery selectors | |
| IstioCNI: created by you or reused | |
| Monitoring ConfigMap: case A, B or C | |
| Step 9: all six pods `2/2`, title check passed | |
| Step 13: page opens over HTTPS, stars alternate | |
| Step 15: Kiali graph shows the full topology | |
| Step 16: `10-check-ready.sh` result | |
| Step 16: `istio_requests_total` query returns data | |
| Scenario 2: 20 of 20 on `reviews-v1` | |
| Scenario 3: split close to 80 and 20; rollback works | |
| Scenario 4: `200` before, `000` after; page still loads | |
| Scenario 5: `200` before, `403` after; details still shown | |
| Scenario 6 (optional): measured times before and after the timeout | |
| Reset returns to the starting state | |
| Anything that looked different from this guide | |

---

## 10. Troubleshooting quick reference

Each step has its own table. These commands help with anything not covered there.

```bash
oc get events -n partner-bookinfo --sort-by=.lastTimestamp | tail -n 20
oc describe istios.sailoperator.io partner-mesh
oc logs deployment/istiod-partner-mesh -n partner-mesh-system --tail=50
oc logs deployment/productpage-v1 -n partner-bookinfo -c istio-proxy --tail=20
oc get gateways.networking.istio.io,virtualservices.networking.istio.io,destinationrules.networking.istio.io,peerauthentications.security.istio.io,authorizationpolicies.security.istio.io -n partner-bookinfo
```

| What you see | Most likely cause | Go to |
|---|---|---|
| Pods without `istio-proxy` | Namespace labels, or pods created before the label | Step 9 |
| Gateway pod cannot pull image `auto` | Gateway injection did not happen | Step 11 |
| `404` through the gateway | `VirtualService` not bound to the `Gateway` | Step 12 |
| `503` after applying a `VirtualService` with subsets | The `DestinationRule` that defines the subsets is missing. Apply file 20 first | Scenario 2 |
| Kiali graph empty | No traffic, missing `PodMonitor`, or monitoring not enabled | Step 15 |
| Kiali does not list the namespace | Label added after Kiali was created | Step 15 |
| Everything worked yesterday, nothing today | The lab was stopped. Start it in RHDP, wait for the pods, run the readiness script | Section 7 |
| A resource type "is not found" although it exists | A short name clashes with another API. Use the full names shown in this guide, for example `gateways.networking.istio.io` | Step 12 |

Kiali is also a troubleshooting tool: its **Istio Config** page lists every mesh resource in the namespace and flags invalid or conflicting ones. The command-line tool `istioctl` is supported for diagnosis as well ([Diagnose and debug with Istioctl](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/troubleshoot-ossm_istioctl_tool_concept)); this guide does not depend on it.

---

## 11. Sources

All product statements in this guide were checked against these pages on 15 December 2026. The documentation site was reorganised during 2026, so these are the current addresses.

Red Hat OpenShift Service Mesh 3.5

1. Service Mesh overview: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview
2. Decide if a service mesh fits your needs: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_decide_if_service_mesh_fits
3. Service Mesh architecture, control plane and data plane: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_architecture_control_data_plane
4. Comparison of sidecar and ambient deployment modes: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_sidecar_ambient_deployment_modes_comparison
5. Component version tables: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/whats_new-openshift_service_mesh_component_versions
6. Release notes for 3.5.1: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/whats_new-openshift_service_mesh_3_5_1
7. Technology Preview features in 3.5: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/whats_new-openshift_service_mesh_version_3_5_technology_preview_features
8. Evaluate platform compatibility: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/plan-ossm_supported_platforms_configurations
9. Install the Service Mesh Operator: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_installing_operator
10. Custom resources overview: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_service_mesh_deployment_resources
11. Deploy a mesh in sidecar mode: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_istio_deployment
12. Example application (Bookinfo): https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_bookinfo_application
13. Install gateway infrastructure: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_about_gateways
14. Control traffic entering and leaving the mesh: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_about_configuring_a_gateway_to_accept_ingress_traffic_2
15. Configure traffic routing: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_configure_traffic_routing
16. Focus mesh resources on specific namespaces (discovery selectors): https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_scoping_service_mesh_with_discoveryselectors
17. Isolate workloads with independent meshes on one cluster: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes
18. Authenticate services with mutual TLS: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_about_mtls
19. Control service access with authorization policies: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_configure_authorization_policies
20. Configure OpenShift Monitoring with Service Mesh sidecar mode: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only
21. Visualize mesh traffic with Kiali: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_kiali_about
22. Extend the web console with the mesh plugin: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_about_console_plugin
23. Feature support, Istio traffic management: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_istio_traffic_management
24. Feature support, security features: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_security_features
25. Feature support, observability features: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_observability_features
26. Feature support, consoles and dashboards: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/reference-ossm_release_notes_consoles_and_dashboards
27. Diagnose and debug with Istioctl: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/troubleshoot-ossm_istioctl_tool_concept
28. Uninstalling OpenShift Service Mesh: https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/html/uninstalling/ossm-uninstalling-openshift-service-mesh

OpenShift Container Platform monitoring

29. Enabling monitoring for user-defined projects (4.20): https://docs.redhat.com/en/documentation/monitoring_stack_for_red_hat_openshift/4.20/html/configuring_user_workload_monitoring/preparing-to-configure-the-monitoring-stack-uwm

Sample application file referenced by the product documentation

30. Bookinfo manifest: https://raw.githubusercontent.com/openshift-service-mesh/istio/release-1.24/samples/bookinfo/platform/kube/bookinfo.yaml
