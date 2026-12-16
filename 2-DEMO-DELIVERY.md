# Guide 2. Demo Delivery and Explanation

Red Hat OpenShift Service Mesh 3.5 partner demo, Edition 2.2, 16 December 2026

This is the presenter's guide: the pitch, the basics of a service mesh, and six short scenarios. Build the environment first with Guide 1 (`1-QUICK-IMPLEMENTATION.md`).

Every scenario has the same five parts, so you can find your place at a glance:

| Part | What it gives you |
|---|---|
| Why show it | The customer problem, in the customer's words. This is the reason the scenario is in the demo |
| Step | What to do, in order, with the command to paste |
| Say | The words to use while you do it |
| Expect | What you and the audience see |
| Land it | The one sentence the audience should remember |

Total time is about 30 minutes. The demo is shown in the browser; the terminal is used only for short prepared commands.

Status, stated plainly: the expected results below come from the Red Hat documentation and from how the Bookinfo application is written. They were not observed in an RHDP cluster by the author. Rehearse once from start to finish before you present.

---

## 1. The pitch

### Say this in 30 seconds

"Every customer who moves to many small services ends up with the same four questions. Who is calling whom? Is that traffic encrypted? Who is allowed to call? And how do we release without fear? Without a mesh, each team answers these in its own application code, and every team answers them differently. OpenShift Service Mesh answers them once, in the platform, without changing the application. In the next half hour I will show you each answer on a running application."

### Three messages to leave behind

1. No code change. The application images in this demo are never rebuilt or edited.
2. One place for the rules. Security, release control and visibility become short, reviewable configuration.
3. Already part of the platform. Service Mesh is included in OpenShift Container Platform and OpenShift Platform Plus, and is not part of OpenShift Kubernetes Engine ([Self-managed Red Hat OpenShift subscription guide](https://www.redhat.com/en/resources/self-managed-openshift-subscription-guide)). Check the current guide before you quote this to a customer.

### Why a partner should care

These are suggestions for the conversation, not Red Hat statements:

- A customer with OpenShift Container Platform already owns the capability. If they do not use it yet, that is an opening that needs no new product sale.
- Each scenario maps to a piece of work a partner can offer: a service map and dependency review, a safer release practice, encryption between services, access rules between services.
- The kit is yours. A partner engineer can build it on a lab with one command.

### Match the emphasis to the room

| Who is in the room | Spend more time on | Keep short |
|---|---|---|
| Sales and presales | The pitch, Scenario 1 and Scenario 3 | Terms and files |
| Architects and developers | Scenarios 2, 3 and 6 | The pitch |
| Security and platform teams | Scenarios 4 and 5, and the questions in section 7 | Scenario 6 |

---

## 2. Service mesh in two minutes

### The problem

Modern applications are many small services that call each other over the network. That brings four recurring worries:

1. Security. Calls inside the cluster are usually plain text, and any pod can call any other pod.
2. Reliability. One slow service can stall everything that depends on it.
3. Release risk. Sending only a little traffic to a new version is hard to do.
4. Visibility. Nobody has one picture of who calls whom, how fast, and with how many errors.

Without a mesh, every team solves these in its own code, in its own language. Red Hat's position is that the mesh handles these concerns at the infrastructure level, so application code stays focused on business logic ([Decide if a service mesh fits your needs](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_decide_if_service_mesh_fits)).

### The idea

A service mesh is a layer between your services that manages how they talk to each other. It needs no change to application code, because it works by intercepting the traffic between services ([Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview)).

A picture that works with any audience: every service is an office, and the mesh puts a trained receptionist at the door of each office. The staff inside work as before. The receptionists check identity badges, talk to each other on a secure line, follow routing instructions from head office, and note every visit. Head office can change the rules for all receptionists at once.

| In the picture | In the product | What it does |
|---|---|---|
| Head office | The control plane, a component called `istiod` | Turns your rules into proxy configuration and issues certificates to workloads |
| Receptionist | The data plane, an Envoy proxy next to each service, called a sidecar | Intercepts traffic and carries out the rules |

Source: [Service Mesh architecture: control plane and data plane](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_architecture_control_data_plane).

### From customer problem to scenario

| If the customer says | The mesh answer | Scenario |
|---|---|---|
| "We cannot see how our services depend on each other" | A live map built from real traffic | 1 |
| "Releases are risky, so we release rarely" | Send 20 percent to the new version, watch, roll back in seconds | 2 and 3 |
| "Auditors want proof that internal traffic is encrypted" | Mutual TLS required by policy, not by code | 4 |
| "Any pod can call our payment service" | Allow rules based on identity | 5 |
| "One slow dependency takes the whole page down" | Timeouts set by the platform | 6 |

Red Hat OpenShift Service Mesh is based on the open source Istio project. Red Hat adds testing, packaging and support, lifecycle management through Operators, and integration with OpenShift monitoring, console and security ([Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview)).

Be honest about the other side as well: a mesh adds components to operate, and in sidecar mode a proxy in every pod costs some CPU and memory. A small application with two or three services may not need one.

---

## 3. What you built, in one table

| Piece | Name in the lab | What it is | Why it is there |
|---|---|---|---|
| Control plane | `partner-mesh` | `istiod`, the head office | Configures all proxies of this demo, separate from anything else in the lab |
| Application | Bookinfo in `partner-bookinfo` | A book page made of four services; `reviews` runs in three versions | Version 1 shows no stars, version 2 black stars, version 3 red stars, so routing is visible on screen |
| Sidecar | Container `istio-proxy` in every pod | The receptionist | Added by the mesh, not by the developers |
| Ingress gateway | `partner-ingressgateway` | The front door of the mesh | Users enter through it, so mesh rules apply from the first hop |
| Kiali | `partner-kiali` | The mesh console | Draws the live service map |
| Outside clients | `plain-client`<br>`traffic-generator` | Two pods that are not in the mesh | One proves the security scenarios, the other keeps the graph alive |

The lab also contains the content of the workshop it was made for, such as student accounts and their projects. None of that is part of this demo. If someone asks, say so and move on.

---

## 4. Fifteen minutes before you start

In the terminal, inside the kit folder:

```bash
bash scripts/20-reset-demo.sh
bash scripts/10-check-ready.sh
bash scripts/30-show.sh urls
```

Go ahead only if the check ends with `RESULT: READY`. The last command prints the two addresses you need. Then set up the screen:

1. Tab 1: the Bookinfo page (first address).
2. Tab 2: Kiali (second address), **Traffic Graph**, namespace `partner-bookinfo`, graph type **Versioned app graph**, time range **Last 1m**, refresh every 10 or 15 seconds. In **Display**, switch on **Traffic Distribution**, **Traffic Animation** and **Security**.
3. Tab 3: OpenShift console, **Workloads**, **Pods**, project `partner-bookinfo`.
4. One terminal in the kit folder, large font.

Two rules for the whole demo:

- The page and the terminal react within seconds, the Kiali graph needs up to a minute. Show the page first, then turn to Kiali.
- The long test commands are wrapped in a small helper, `scripts/30-show.sh`. It prints the real command before running it, so the audience sees exactly what is executed and you never paste a long line on stage.

---

## 5. The demo

### Run sheet

| Scenario | Minutes | The question it answers | Line to land |
|---|---|---|---|
| Opening | 2 | What will I see? | Nothing in the application changes today |
| 1. See the mesh | 5 | Who is calling whom? | The map draws itself from real traffic |
| 2. Control routing | 3 | Can we decide where traffic goes? | Routing is a rule, not an accident |
| 3. Canary and rollback | 4 | How do we release without fear? | Shift, observe, decide |
| 4. Strict mutual TLS | 4 | Is internal traffic encrypted? | Encryption is a policy you can prove |
| 5. Authorization | 4 | Who is allowed to call? | Access follows identity, not IP address |
| 6. Timeout, optional | 4 | What if a dependency is slow? | The page degrades, it does not hang |
| Close | 2 | What do I do next? | Start with one application and its map |

### Opening (2 minutes)

**Why open this way.** The audience must know from the first minute that the application is untouched. Every later scenario builds on that.

**Say:** "This is an ordinary application made of several services. We will not change its code or its container images at any point. Everything you see is done by the platform, which places a small proxy next to each service and steers those proxies from one place."

Then give the 30 second pitch from section 1 and the receptionist picture from section 2.

### Scenario 1. See the mesh (5 minutes)

**Why show it.** Customers say: "We cannot see how our services depend on each other." Diagrams are out of date the day they are drawn. The mesh sees every call, so it can draw the truth.

**New terms.** A sidecar is the proxy container the mesh adds to a pod. Kiali is the console that visualises the mesh ([Visualize mesh traffic with Kiali](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_kiali_about)).

**Step 1.** Tab 1: refresh the Bookinfo page a few times.

**Expect:** the review stars change between none, black and red.

**Say:** "Three versions of the reviews service run at the same time, which is why the stars change. Remember that; we will take control of it in a moment."

**Step 2.** Tab 3: click the pod whose name starts with `productpage-v1` and show the container `istio-proxy`.

**Say:** "This second container is the sidecar. Nobody in the application team added it. The platform did."

**Step 3.** Console, **Ecosystem**, **Installed Operators**, **Red Hat OpenShift Service Mesh 3 Operator**, tab **Istio**: show `partner-mesh` as **Healthy**.

**Say:** "This one resource is our control plane. An Operator installed it and keeps it up to date."

**Step 4.** Tab 2: walk the Kiali graph from left to right and click the edge into `reviews`.

**Expect:** request rates, response codes and a lock icon on the connections.

**Say:** "Nobody drew this map. It is built from live traffic, and the lock icons show that traffic between the proxies is already encrypted."

**Land it:** "Before we changed a single setting, we can see how the application really behaves, in any programming language."

### Scenario 2. Control routing (3 minutes)

**Why show it.** Customers say: "We cannot decide which version a user gets." Without a mesh, traffic is spread across pods by chance. This scenario shows that the platform can direct it by rule.

**New terms.** A `DestinationRule` gives names (subsets `v1`, `v2`, `v3`) to the groups of `reviews` pods. A `VirtualService` says what share of traffic each named group receives ([Configure traffic routing](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_configure_traffic_routing)).

**Step 1.** Apply the two files.

```bash
oc apply -f manifests/demo/20-reviews-destinationrule.yaml
oc apply -f manifests/demo/21-reviews-v1.yaml
```

**Say:** "Until now, traffic was spread across the versions by chance. With two small files it follows a rule: everything goes to version 1."

**Step 2.** Tab 1: refresh several times.

**Expect:** the stars are gone and stay gone. In Kiali, within a minute, the edges to `v2` and `v3` turn grey.

**Step 3.** Give the audience a number. The helper asks for the page 20 times and counts which version answered.

```bash
bash scripts/30-show.sh count
```

**Expect:** all 20 answers come from `reviews-v1`.

**Land it:** "Where traffic goes is now a declared rule that can be reviewed, not an accident of load balancing."

### Scenario 3. Canary release and rollback (4 minutes)

**Why show it.** Customers say: "Releases are risky, so we release rarely." This scenario turns a release from a single event into a dial that can be turned up or back.

**New term.** A canary release sends a small share of real traffic to a new version before everyone gets it.

**Step 1.** Send 20 percent of the traffic to version 3, then count.

```bash
oc apply -f manifests/demo/22-reviews-canary-80-20.yaml
bash scripts/30-show.sh count
```

**Expect:** about 16 answers from `reviews-v1` and 4 from `reviews-v3`. The split is random, so 14 and 6 is normal. On tab 1 you see mostly no stars and now and then red stars. Kiali shows edge labels near 80 and 20 percent.

**Say:** "Version 3 is our new release. We give it 20 percent of real traffic and watch it. Now suppose it showed errors."

**Step 2.** Roll back.

```bash
oc apply -f manifests/demo/21-reviews-v1.yaml
```

**Expect:** refresh tab 1; the red stars are gone.

**Say:** "That was the rollback. No pod was restarted and nothing was deployed again."

**Land it:** "Releasing changes from deploy and hope to shift, observe, decide."

### Scenario 4. Strict mutual TLS (4 minutes)

**Why show it.** Customers say: "Auditors want proof that internal traffic is encrypted." Proving that in every application is expensive. Here it is one policy, and a failed call is the proof.

**New terms.** Mutual TLS (mTLS) means both sides of a connection prove their identity with a certificate, and the traffic is encrypted. By default the mesh is `PERMISSIVE`: proxies use mTLS with each other and still accept plain text from outside the mesh. `STRICT` refuses plain text. The resource that sets this is a `PeerAuthentication` ([Authenticate services with mutual TLS](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_about_mtls)).

**Step 1.** Call the application from the pod that is outside the mesh.

```bash
bash scripts/30-show.sh outside
```

**Expect:** `HTTP 200`.

**Say:** "Any pod in this cluster can reach the service in plain text today."

**Step 2.** Require mutual TLS.

```bash
oc apply -f manifests/demo/23-mtls-strict.yaml
```

**Say:** "One small file. The next call will fail, and the failure is the proof."

**Step 3.** Wait five seconds, then repeat the call.

```bash
bash scripts/30-show.sh outside
```

**Expect:** `HTTP 000` and a note that ends with "exit code 56".

**Step 4.** Tab 1: refresh. The page still loads.

**Say:** "Real users are not affected, because they enter through the gateway, which is part of the mesh."

**Land it:** "Encrypted in transit with verified identity is now a policy you can show an auditor."

### Scenario 5. Authorization policy (4 minutes)

**Why show it.** Customers say: "Any pod can call our payment service." Encryption alone does not stop that. This scenario shows who may call whom, enforced by the platform.

**New terms.** Every workload in the mesh has an identity taken from its service account, written as `cluster.local/ns/<namespace>/sa/<service account>`. An `AuthorizationPolicy` with action `ALLOW` permits what its rules describe and refuses everything else ([Control service access with authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_configure_authorization_policies)).

**Step 1.** Let `ratings` call `details`. It has no business reason to do so.

```bash
bash scripts/30-show.sh ratings
```

**Expect:** `HTTP 200`.

**Say:** "The ratings service has no reason to call details, but today nothing stops it."

**Step 2.** Allow only the product page to call `details`.

```bash
oc apply -f manifests/demo/24-details-authz.yaml
```

**Step 3.** Wait five seconds, then repeat the call.

```bash
bash scripts/30-show.sh ratings
```

**Expect:** `HTTP 403` and the words "RBAC: access denied".

**Step 4.** Tab 1: refresh. The book details are still shown, because `productpage` is on the allow list.

**Say:** "Encryption tells us the traffic is private. This tells us who is allowed to call. Only the product page may call details; everyone else is refused."

**Land it:** "The rule is enforced by the proxy in front of the service, on a cryptographic identity, not on an IP address that changes with every restart. That is zero trust between services in practice."

### Scenario 6, optional. Timeout on a slow dependency (4 minutes)

Show this only if it behaved as described in your rehearsal; the timings depend on the real application.

**Why show it.** Customers say: "One slow dependency takes the whole page down." Teams usually fix that with timeout code in every service. Here the platform sets the limit.

**New terms.** A timeout is the longest time the mesh waits for an answer. Fault injection is a deliberate, artificial delay, used here only as a test aid to create the problem.

**Step 1.** Make a dependency slow, then measure the page.

```bash
oc apply -f manifests/demo/25-reviews-v2.yaml
oc apply -f manifests/demo/26-ratings-delay.yaml
bash scripts/30-show.sh time
```

**Expect:** `HTTP 200` in a little over 2 seconds. Tab 1 loads slowly and shows black stars.

**Say:** "Nothing is broken, but every user now waits for the slowest service. I added that delay myself, to simulate a slow dependency."

**Step 2.** Add a timeout of half a second, then measure again.

```bash
oc apply -f manifests/demo/27-reviews-v2-timeout.yaml
bash scripts/30-show.sh time
```

**Expect:** `HTTP 200` in roughly 1 second. On tab 1 the reviews area shows an error heading and the text "Sorry, product reviews are currently unavailable for this book."

**Say:** "Now the platform sets a limit. The rest of the page is back to normal speed."

**Land it:** "The page degrades instead of hanging, and the limit was set by the platform, without a code change."

### Close (2 minutes)

**Why close this way.** The reset proves that everything shown was configuration, and the last sentence gives the partner a next step.

```bash
bash scripts/20-reset-demo.sh
```

**Say:** "That one command removed everything we changed. The application images never changed. We added visibility, controlled a release, enforced encryption and restricted access, each with a few lines of configuration that can live in Git and be reviewed like any other change."

**Say, as the last sentence:** "My suggestion for a next step: take one application that already runs on OpenShift at one of your customers, and show them its service map. This kit and its two guides are yours to repeat the demo."

---

## 6. If something does not match on stage

| What you see | What to do |
|---|---|
| Versions still mix after Scenario 2 | Wait ten seconds and refresh; the rule needs a moment to reach every proxy |
| The page shows an error after a routing change | The `DestinationRule` (file 20) is missing. Run the two Scenario 2 commands again |
| Kiali has not changed yet | Keep talking for 30 seconds; the graph shows the last minute of traffic |
| Product details disappear in Scenario 5 | Reset (first line below) and move on. The readiness check reports the cause, a trust domain other than `cluster.local` |
| Anything else | Reset, wait ten seconds, and continue with the next scenario |

```bash
bash scripts/20-reset-demo.sh
oc apply -f manifests/demo/20-reviews-destinationrule.yaml
```

The first line is the reset. Scenarios 3 and 6 use the version names that Scenario 2 defines, so after a reset run the second line before either of them.

---

## 7. Questions partners usually ask

| Question | Short answer | Source |
|---|---|---|
| Does the customer have to buy it separately? | It is included in OpenShift Container Platform and OpenShift Platform Plus, and not in OpenShift Kubernetes Engine | [Self-managed Red Hat OpenShift subscription guide](https://www.redhat.com/en/resources/self-managed-openshift-subscription-guide) |
| Do applications need code changes? | No. The mesh is a transparent layer that intercepts traffic between services | [Service Mesh overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_service_mesh_overview) |
| What does the sidecar cost? | A proxy per pod, so more CPU and memory per pod. Ambient mode lowers that with a shared node agent | [Comparison of sidecar and ambient deployment modes](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/discover-ossm_sidecar_ambient_deployment_modes_comparison) |
| Is traffic encrypted before STRICT is set? | Between sidecars yes, automatically. STRICT additionally refuses plain text | [Authenticate services with mutual TLS](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/secure-ossm_about_mtls) |
| Can several teams have their own mesh on one cluster? | Yes, in sidecar mode, with unique names and discovery selectors that do not overlap. This demo is built that way | [Isolate workloads with independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes) |
| Do discovery selectors isolate tenants securely? | No. They limit what the control plane watches and are not a security boundary | [Focus mesh resources on specific namespaces](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/configure-ossm_scoping_service_mesh_with_discoveryselectors) |
| Where do the metrics live? | In OpenShift monitoring; Kiali reads them from there | [Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only) |

Not shown in this demo, on purpose: ambient mode, distributed tracing, multi-cluster and Technology Preview features. The reference guide in the `reference` folder explains each file and each step in full.
