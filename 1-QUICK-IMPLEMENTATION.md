# Guide 1. Quick Implementation

Red Hat OpenShift Service Mesh 3.5 partner demo, Edition 2.2, 16 December 2026

This guide builds the complete demo environment with copy-and-paste commands. It explains only what you need in order to run it. For what to show and what to say, open Guide 2 (`2-DEMO-DELIVERY.md`). For the reasoning behind every step, open the reference guide in the `reference` folder.

| | |
|---|---|
| You need | The RHDP lab "Getting Started with OpenShift" with its administrator login; OpenShift 4.20 or later; a GitHub account; a terminal |
| You type | Four short blocks in the lab terminal |
| Time | About 15 to 25 minutes, most of it waiting. This is an estimate and has not been timed in a lab |
| Result | A separate mesh `partner-mesh`, the Bookinfo application, a gateway, Kiali, and a `RESULT: READY` line |

Status, stated plainly: the installer was tested against a simulated OpenShift control plane, not inside an RHDP cluster. Your first run is the real test, and the last line of its output tells you whether it passed.

---

## About the lab you ordered

The lab is the RHDP workshop "Getting Started with OpenShift" (catalog name "OCP4 Getting Started Workshop"). It is a developer workshop with its own lab guide and student accounts ([OpenShift Starter Guides](https://redhat-scholars.github.io/openshift-starter-guides/rhs-openshift-starter-guides/4.21/common-explore.html)). For this demo only three things about it matter:

- You use the cluster as a platform only. The installer creates its own three namespaces and its own mesh. It does not touch the workshop applications or the student projects.
- You need the administrator login of the lab, not a student account such as `user1`. Installing an Operator needs cluster-admin rights. Block 1 checks this.
- Service Mesh 3.5 needs OpenShift 4.20 or later ([Service Mesh 3.5 release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/html/release_notes/ossm-release-notes)). This lab runs OpenShift 4.21.45 (seen in the lab on 16 December 2026), and Red Hat lists 4.21 as a supported version for Service Mesh 3.5 ([OpenShift Operator Life Cycles](https://access.redhat.com/support/policy/updates/openshift_operators)). Block 1 shows the version again in ten seconds, before anything is changed.

---

## Part A. Put the kit on GitHub (once, about 3 minutes)

Why: the lab terminal can then fetch the kit with one command. You do not need to copy files to the lab by hand, and every later lab starts from the same tested files.

Create the repository as **Public**. The kit contains no passwords or tokens, and a public repository can be fetched from the lab without any login. Do not tick "Add a README", so that the repository starts empty.

### Option 1. In the browser (no tools needed)

1. Unzip `ossm-partner-demo.zip` on your laptop.
2. On GitHub, click **+** at the top right, then **New repository**. Name it `ossm-partner-demo`, choose **Public**, click **Create repository** ([Creating a new repository](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository)).
3. On the empty repository page, click the link **uploading an existing file**.
4. Open the unzipped `ossm-partner-demo` folder, select everything inside it (`README.md`, the two guides, `manifests`, `scripts`, `reference`) and drag it into the browser. Drag the contents, not the folder itself. GitHub accepts up to 100 files in one upload; the kit has about 40 ([Adding a file to a repository](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository)).
5. Click **Commit changes**.

### Option 2. From a terminal on your laptop

Create the empty repository as in step 2 above, then replace the user name in the first line and paste the block ([Adding locally hosted code to GitHub](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)):

```bash
GH_USER=your-github-user-name
unzip -q ossm-partner-demo.zip
cd ossm-partner-demo
git init -b main
git add .
git commit -m "Service Mesh partner demo kit"
git remote add origin "https://github.com/${GH_USER}/ossm-partner-demo.git"
git push -u origin main
```

If `git` asks who you are or asks for a password, use Option 1 instead; it needs no setup.

Check, for both options: open `https://github.com/your-github-user-name/ossm-partner-demo` in the browser. You should see `README.md`, `manifests` and `scripts` at the top level.

---

## Part B. Build the demo in the lab

### Block 1. Log in to the cluster

1. In RHDP, open your list of services and wait until "Getting Started with OpenShift" (the name is followed by a short code) is ready. Note the address of the OpenShift console and the administrator user name and password that RHDP gives you for this lab.
2. Open the OpenShift console and log in as that administrator.
3. Open a terminal. The table below this list shows the three choices; take the first one that you have.
4. In the console, click your user name at the top right, then **Copy login command**, then **Display Token**. Copy the whole `oc login --token=... --server=...` line and paste it into the terminal. If it asks whether to use an insecure connection, answer `y`; lab clusters often use their own certificate authority.

| Terminal | When you have it | Good to know |
|---|---|---|
| A terminal offered by the lab | RHDP shows a terminal or an SSH command for this lab | It may already be logged in. Step 4 does no harm |
| The web terminal of the console | The command line terminal icon is in the top bar of the console. It is there only if the lab has the Web Terminal Operator | Before you click **Start**, click **Timeout** and set 1 hour. It is already logged in, so skip step 4 |
| Your own laptop | Always | If it has no `oc`: click the question mark at the top right of the console, then **Command Line Tools**, and download `oc` |

Source for the web terminal: [OpenShift 4.21 web terminal documentation](https://docs.redhat.com/en/documentation/openshift_container_platform/4.21/html/web_console/web-terminal).

Then run:

```bash
oc whoami
oc version
oc auth can-i '*' '*' --all-namespaces
```

Expected, in this order: the administrator user name, a `Server Version` of 4.20 or later (4.21.45 in this lab on 16 December 2026), and the word `yes`.

| If you see | It means | What to do |
|---|---|---|
| A name such as `user1`, or `no` in the last line | You are logged in as a student | Log out of the console, log in as the administrator, and repeat step 4 |
| A `Server Version` below 4.20 | This lab cannot run Service Mesh 3.5 | Stop here. Order an RHDP OpenShift cluster that offers version 4.20 or later and use this guide there |

### Block 2. Fetch the kit from GitHub

Replace the user name in the first line, then paste:

```bash
GH_USER=your-github-user-name
git clone "https://github.com/${GH_USER}/ossm-partner-demo.git"
cd ossm-partner-demo
ls scripts/01-install.sh
```

Expected last line: `scripts/01-install.sh`.

If the terminal has no `git`, use this instead ([Downloading source code archives](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)):

```bash
GH_USER=your-github-user-name
REPO="https://github.com/${GH_USER}/ossm-partner-demo"
curl -sL "${REPO}/archive/refs/heads/main.tar.gz" | tar xz
cd ossm-partner-demo-main
ls scripts/01-install.sh
```

### Block 3. Install everything

```bash
bash scripts/01-install.sh
```

Leave it running. It prints each command before running it and waits until the cluster confirms each stage. The end of a successful run looks like this (the counts will differ):

```text
26 PASS, 2 WARN, 0 STOP
RESULT: READY. Metrics and the Kiali graph need a few minutes of traffic before they fill in.

Done.
```

`0 STOP` and `RESULT: READY` mean the environment is built. Read any `WARN` line; each one says what to look at.

### Block 4. Open the two pages

Print the two addresses:

```bash
bash scripts/30-show.sh urls
```

1. Open the Bookinfo address and refresh a few times. The review stars change between none, black and red.
2. Open the Kiali address, choose **Log In With OpenShift**, sign in with the same administrator user and allow the requested permissions.
3. In Kiali choose **Traffic Graph** and the namespace `partner-bookinfo`. The graph fills in after two to three minutes of traffic.

You are done. Continue with Guide 2.

---

## What the installer does, and why

It runs twelve stages in this order. Each stage is the same as the matching step of the reference guide.

| Stage | What it does | Why |
|---|---|---|
| `preflight` | Reads the cluster and changes nothing | Confirms version, admin rights, and that an existing mesh in the lab will not be disturbed ([independent meshes on one cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/optimize-ossm_isolate_workloads_multiple_meshes)) |
| `operators` | Installs the Service Mesh 3 Operator and the Kiali Operator, unless they are already there | An Operator is the software that installs and looks after a product on OpenShift |
| `monitoring` | Switches on monitoring for user projects and keeps a backup of the existing setting | The mesh metrics are stored in OpenShift monitoring; Kiali reads them from there |
| `namespaces` | Creates three labelled namespaces | One for the control plane, one for the application, one for clients outside the mesh |
| `cni` | Creates the Istio CNI plugin, or reuses the one in the lab | It lets sidecars intercept traffic without giving application pods extra privileges. A cluster has one |
| `mesh` | Creates the control plane `partner-mesh` | This is `istiod`, the head office that configures every proxy |
| `telemetry` | Connects the control plane to monitoring | So that its metrics are collected |
| `app` | Deploys Bookinfo and confirms every pod has the `istio-proxy` sidecar | The sample application, now inside the mesh |
| `gateway` | Installs the ingress gateway, its routing and an HTTPS Route | The controlled front door from the browser into the mesh |
| `clients` | Starts a plain client and a traffic generator outside the mesh | Needed for the security scenarios and to keep the graph alive |
| `kiali` | Deploys Kiali for this mesh | The console that draws the live service map |
| `ready` | Runs the readiness check | Proves the result before you present |

Product background for these stages: [Install the Service Mesh Operator](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_installing_operator), [Custom resources overview](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/install-ossm_service_mesh_deployment_resources), [Configure OpenShift Monitoring with Service Mesh sidecar mode](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/observe-ossm_config_openshift_monitoring_only).

---

## If the installer stops

It never rolls anything back and it is safe to run again. On a failure it prints the stage name and the exact command to continue, for example:

```text
FAILED in stage "app": ...
Nothing was rolled back. After fixing the cause, continue with:
  bash scripts/01-install.sh --from app
```

Fix the cause with the table below, then run the command the installer printed.

| What you see | What to do |
|---|---|
| `STOP  You are not logged in` | Repeat Block 1 |
| `STOP  You do not have cluster-admin rights` | You are logged in as a student. Repeat Block 1 with the administrator login |
| `git clone` says the repository was not found | Check the user name in `GH_USER`, and that the repository is Public |
| A `STOP` line in the `preflight` stage | Read the line; it names the cause (for example an OpenShift version below 4.20, or a user without cluster-admin rights). Nothing was changed yet |
| `STOP` naming an existing `Istio` without `discoverySelectors`, an ambient mesh, or Service Mesh 2 | The lab already runs a mesh that cannot share the cluster with a second one. Nothing was changed. Use an RHDP OpenShift cluster that has no service mesh installed, and repeat Part B there |
| The `operators` stage waits and then fails | In the console open **Ecosystem**, **Installed Operators** and look at the status of the two Operators. Then continue from the stage `operators` |
| The `app` stage reports pods without `istio-proxy` | Run help command 1 below. Its output must contain both labels listed under the help commands. Then continue from the stage `namespaces` |
| A pod stays in `Pending` | Run help command 2 below. A line with `Insufficient cpu` or `Insufficient memory` means the lab cluster is full. Nothing is damaged; use a lab with more free capacity |
| The web terminal closed while the installer was running | Open it again, repeat Block 2 and Block 3. Running the installer again is safe |
| A pod stays in `ImagePullBackOff` | Run help command 2 below and check that the lab can reach `quay.io` and `registry.access.redhat.com` |
| `NOTE  The product page returned HTTP ...` | Wait one minute and open the URL in the browser. The readiness check at the end tests it again |
| Kiali graph is empty | Wait three minutes, set the time range to **Last 5m**, and check that the namespace `partner-bookinfo` is selected |
| A wait ends too early on a slow lab | Run help command 3 below. It starts again from the beginning, which is safe, and allows 20 minutes per item instead of 10 |

Help commands, one per line:

```bash
oc get namespace partner-bookinfo --show-labels
oc get events -n partner-bookinfo --sort-by=.lastTimestamp
WAIT_SECONDS=1200 bash scripts/01-install.sh
```

The two labels that help command 1 must show:

```text
partner-mesh=enabled
istio.io/rev=partner-mesh
```

Other ways to start the installer (replace `kiali` with any stage name from the table above):

```bash
bash scripts/01-install.sh --list
bash scripts/01-install.sh kiali
bash scripts/01-install.sh --from kiali
```

The first line lists the stage names, the second runs one stage only, the third runs from that stage to the end.

---

## Commands for later

```bash
bash scripts/10-check-ready.sh
bash scripts/30-show.sh urls
bash scripts/20-reset-demo.sh
bash scripts/90-cleanup.sh --yes
```

| Line | What it does |
|---|---|
| 1 | Checks that the environment is ready to present |
| 2 | Prints the Bookinfo and Kiali addresses |
| 3 | Undoes the scenario changes, back to the starting state |
| 4 | Removes everything the demo created |

- If the lab was stopped overnight, start it in RHDP, wait a few minutes, then run the readiness check.
- If you use the web terminal and the kit folder is gone after the terminal restarted, repeat Block 2. The demo in the cluster is not affected.
- The cleanup removes the three demo namespaces and the `Istio` resource. It leaves the Operators, the shared Istio CNI and the monitoring setting in place, because the lab may use them; the reference guide, section 8, shows how to remove those as well ([Uninstalling OpenShift Service Mesh](https://docs.redhat.com/en/documentation/red_hat_openshift_service_mesh/3.5/html/uninstalling/ossm-uninstalling-openshift-service-mesh)).
- Always start the scripts with the word `bash`, as shown. Files uploaded through the GitHub web page lose their "executable" flag, and starting them this way makes that irrelevant.
