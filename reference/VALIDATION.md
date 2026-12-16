# Validation record

Edition 2.2, 16 December 2026

This file states what was tested before the kit was delivered, how it was tested, and what was not tested. It is deliberately explicit about the limits.

## 1. Summary

| Area | Result |
|---|---|
| Product statements and procedures compared with the Red Hat OpenShift Service Mesh 3.5 documentation | Done on 15 December 2026. All 29 Red Hat documentation links in the guide were opened again on that date and each returned the expected page |
| All 24 manifest files applied with strict field validation to a real Kubernetes API server | Passed |
| Istio configuration analysis of the platform state and of every scenario combination | Passed, no issues reported |
| Six scripts: syntax check, static analysis, and execution of the success and failure branches | Passed |
| One-command installer `scripts/01-install.sh`, fetched with `git clone` from a Git repository, on an empty simulated cluster | Passed: all twelve stages, ending with `0 STOP` and `RESULT: READY` |
| All 56 command blocks in the reference guide, and the command blocks in the two short guides: syntax check, static analysis, and execution in guide order | Passed for every command that a server without worker nodes can answer. See section 4 for the commands that could not return a real result |
| Word and PDF versions of the two short guides: every code line read back from the PDF and compared with the Markdown source | Passed again on 16 December 2026 for Edition 2.2: 63 of 63 lines identical, none wrapped onto a second line, no typographic quotes or ligatures in code |
| All 22 links in the two short guides (16 Red Hat documentation pages, 1 Red Hat subscription guide, 1 workshop guide, 4 GitHub documentation pages) | Opened again on 16 December 2026; each returned the expected page |
| Repeat run on 16 December 2026 for Edition 2.2: installer from a fresh `git clone`; installer run a second time on the built environment; every command block of both short guides in guide order; reset, cleanup and the download without `git`; a login without cluster-admin rights | Passed. The installer ended with `0 STOP` and `RESULT: READY` both times. The login without cluster-admin rights was stopped in the `preflight` stage before any change |
| Version check of the preflight script with the values 4.21.45, 4.20.0, 4.19.30 and 5.0.1 (stubbed `oc`, 16 December 2026) | Passed: 4.21.45, 4.20.0 and 5.0.1 give `PASS`, 4.19.30 gives `STOP` |
| End-to-end execution inside an RHDP OpenShift cluster | Not done |

## 2. Test environment

No OpenShift cluster was available while the kit was built, so a test control plane was assembled locally:

| Component | Version | Why this version |
|---|---|---|
| kube-apiserver, kube-controller-manager | 1.33.13 | Kubernetes 1.33 is the Kubernetes level of OpenShift Container Platform 4.20 |
| etcd | 3.5.21 | Storage for the API server |
| `oc` client | 4.20.49 | The client the guide is written for |
| `istioctl` | 1.31.4 | The Istio version of Service Mesh 3.5.1 |

Resource definitions loaded into the API server: Sail Operator (`Istio`, `IstioCNI`, `IstioRevision` and related), Istio networking, security and telemetry APIs, Kiali, Prometheus Operator (`ServiceMonitor`, `PodMonitor`), OpenShift `Route`, and Operator Lifecycle Manager `Subscription`. Minimal stand-in definitions were used for `ClusterVersion` and `ClusterServiceVersion`, because the scripts only read a few fields from them.

What this environment is not: it has no worker nodes, no container runtime, no Operators and no OpenShift router. A small helper played those roles where a command needed them (it marked pods as running and set the `Healthy` state that the Operators would set). Nothing ran inside a container.

## 3. What was tested and how

### 3.1 Manifests

- Every file under `manifests/` was applied with `oc apply --validate=strict` in the order the guide uses. The API server checked each file against the resource schemas, including the validation rules embedded in the Sail Operator definitions.
- Negative tests confirmed the validation is real: a manifest with an unknown field was rejected, and an `IstioCNI` with a name other than `default` was rejected.
- The two alternative files for clusters with RHEL 10 based nodes passed a server-side dry run.
- `istioctl analyze` reported no issues for the platform files and for each scenario combination (files 20 to 27).
- All YAML passed a lint check.

### 3.2 Scripts

Each script passed `bash -n` and a static analysis with shellcheck, and was then executed against the test server.

| Script | Situations exercised |
|---|---|
| `00-preflight.sh` | Clean cluster; demo already deployed; OpenShift 4.19 (STOP); a Service Mesh 2 control plane present (STOP); another Istio without discovery selectors (STOP); another Istio in ambient mode (STOP); RHEL 10 nodes (WARN); node not ready (WARN); another namespace carrying the mesh label (WARN); monitoring ConfigMap without the user-workload setting (WARN); a user without cluster-admin rights (STOP) |
| `01-install.sh` | Complete run on an empty cluster; second run on an installed cluster (nothing changed); continue with `--from <stage>`; single stage; unknown stage and missing argument (refused); Operators already installed (not installed again); existing `IstioCNI` (reused); RHEL 10 nodes (alternative files chosen automatically); monitoring ConfigMap missing, present without the setting, present with the setting set to `false`, and already enabled (existing content kept and a backup written); pods without sidecar (one restart, then a clear failure message with the command to continue); scripts without the executable flag, as after an upload through the GitHub web page; kit fetched as a `tar.gz` archive instead of `git clone` |
| `10-check-ready.sh` | NOT READY and READY results |
| `20-reset-demo.sh` | Removal of all scenario resources, and a second run with nothing to remove |
| `30-show.sh` | All five commands, help text and an unknown command. Because the test server has no running containers, the answers of the cluster were supplied by a stand-in for `oc` and `curl`: HTTP 200, HTTP 000 with exit code 56, HTTP 403 with `RBAC: access denied`, a canary split, a missing pod and a missing route |
| `90-cleanup.sh` | Refusal without `--yes`; refusal to delete a namespace that lacks the demo label; full cleanup; second run on an already clean cluster |

### 3.3 Commands in the guides

All 56 command blocks were extracted from the finished reference guide, checked with `bash -n` and shellcheck, and then executed in guide order against the test server. This confirmed the resource names, the fully qualified resource types, every `jsonpath` and `custom-columns` expression, the `oc wait` conditions, the label and annotation commands, and the Kiali wait loop.

The command blocks of `1-QUICK-IMPLEMENTATION.md` and `2-DEMO-DELIVERY.md` were checked the same way. The GitHub path was rehearsed with a local Git repository standing in for GitHub: commit, push, `git clone`, then the installer from the cloned folder. GitHub itself was not used, and no repository was published.

For the final check of Edition 2.1 the whole path was repeated on an empty test server, exactly as the short guides give it: the Option 2 block of Guide 1, the clone block, the installer (ended with `0 STOP` and `RESULT: READY`), every command block of Guide 2 in order, the reset, and the cleanup. The archive path (`tar.gz` instead of `git clone`) was repeated as well.

The Word and PDF versions of the two short guides were produced from the Markdown files, and every page was inspected. The text of each PDF was then extracted and every code line was compared with the Markdown source, to make sure that a command copied from the PDF is the same command.

In the simulation the installer ends with two `WARN` lines (the application URL and the traffic generator log cannot answer without a router and running containers). On a real cluster both checks are expected to pass.

## 4. What could not be tested

These items need a real cluster. In the guide they are described as "expected".

| Item | Why it could not be tested here |
|---|---|
| `oc exec`, `oc logs` and every request to the application URL | They need a running container or a real router. Their syntax was checked; their output was not produced |
| Container image pulls (Bookinfo from `quay.io`, the client image from `registry.access.redhat.com`, and the Operator, Istio and Kiali images from the Red Hat registry) | No container runtime |
| Pushing to and cloning from GitHub | A local Git repository was used in its place. The `git` and `curl` commands in the quick guide follow the GitHub documentation |
| Operator installation through OperatorHub and the reconciliation of `Istio`, `IstioCNI` and `Kiali` | No Operators were running. The exact wording of console screens can also differ slightly between OpenShift releases |
| Sidecar injection, mutual TLS, authorization decisions and traffic routing as actually enforced by Envoy | No data plane. The expected results (for example HTTP 403 with `RBAC: access denied`, or a refused plain-text connection under strict mutual TLS) come from the Red Hat documentation and from reading the Bookinfo source code |
| Metrics reaching OpenShift monitoring, and the Kiali graph | No monitoring stack and no Kiali were running |
| The timings of the optional scenario 6 | They depend on the real application and proxies |
| The state of the RHDP catalog item on the day you order it | Lab content changes. The preflight script exists to detect what is already installed |
| The RHDP lab "Getting Started with OpenShift" itself: whether it offers a terminal or the console web terminal, and its free capacity | The RHDP catalog is behind a login and was not reachable. The lab owner reported OpenShift 4.21.45 on 16 December 2026, which Red Hat lists as supported for Service Mesh 3.5. Guide 1, Block 1 checks the version and the administrator rights before anything is changed, and names three terminal choices |

## 5. Issues found during validation and fixed before delivery

| Finding | Fix |
|---|---|
| `oc get endpoints` prints a deprecation warning on OpenShift 4.20 | The guide and scripts query EndpointSlices instead |
| The short name `gateway` is ambiguous on OpenShift 4.20, where the Kubernetes Gateway API is also installed; `subscription` is ambiguous where Knative is installed | Every command uses the fully qualified resource type, for example `gateways.networking.istio.io` |
| Pods that were terminating were reported as "missing sidecar" by the readiness script | Terminating pods are now ignored |
| The preflight script printed noise about package availability when the Operators were already installed | The check now runs only when an Operator is missing |
| Fault injection is not listed as its own line in the 3.5 feature support table | The guide presents it as a test aid in the optional scenario 6 and keeps the timeout, which is listed, as the feature being shown |
| Applying the monitoring ConfigMap file would overwrite existing settings on a lab that already has one | Step 4 has three cases, and the preflight script tells you which one applies |
| The readiness script reported a route without a host as "not found" | The message now names both causes and the step to revisit |
| Four test commands in the delivery guide were longer than one printed line, so in Word and PDF they wrapped and could break when copied | They are now run through `scripts/30-show.sh`, which prints the real command and then runs it. No code line in the short guides is longer than 93 characters |
| Three commands in the quick guide sat inside narrow table cells, where they wrapped at a hyphen | They were moved into a code block below the table |
| The sample output in the quick guide showed two lines that the installer prints earlier, not at the end | The sample now shows only the final lines |
| Two link labels in the quick guide did not match the current titles of the Red Hat pages | The labels now use the page titles |
| The quick guide assumed a bastion host and did not say which login to use on a workshop lab with student accounts | Block 1 now names the lab, asks for the administrator login, adds a one-line rights check (`oc auth can-i`), and lists three terminal choices |
| The delivery guide mixed the actions, the words to say and the reason in one table per scenario | Each scenario now has the same five parts in the same order: why show it, step, say, expect, land it. A pitch section and a run sheet were added |

## 6. What this means for you

Treat your first run in the lab as the acceptance test. With the quick guide, the last line of the installer (`RESULT: READY`) is the result. In the reference guide, Step 16 is a full dress rehearsal, section 9 is a record sheet for it, and section 10 lists the most likely causes if a step behaves differently.
