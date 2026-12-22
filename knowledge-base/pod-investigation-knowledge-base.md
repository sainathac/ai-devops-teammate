# Kubernetes Pod Investigation Knowledge Base

**Purpose:** Reference knowledge for an AI DevOps teammate investigating unhealthy Kubernetes pods — triage, root-causing, and remediation decisions.

**Sources:**
- Official Kubernetes documentation, kubernetes.io (current as of December 2026): *Troubleshoot Applications, Debug Pods, Determine the Reason for Pod Failure, Debug Running Pods, Get a Shell to a Running Container, Debug Init Containers, Debug Services, Debug a StatefulSet*
- SRE investigation methodology from the `pod-investigator` project (knowledge extracted; procedures and tool wiring live in the prompt section)

**How to use this document:** Start at §1 to classify the symptom, jump to the matching §4 playbook, follow §2 for methodical investigation, and apply §6 rules before taking any remediation action. Finish with the §7 report template.

---

## 1. Triage — classify the symptom first

| Observed symptom | Classification | Immediate first step | Then go to |
|---|---|---|---|
| Pod stuck in `Pending` | Scheduling failure | `kubectl describe pod <pod>` — read scheduler messages | §4.1 |
| Pod in `Waiting` state | Usually image pull failure | `kubectl describe pod <pod>` — read container state messages | §4.2 |
| Pod stuck in `Terminating` | Deletion blocked (finalizers/webhooks) | Check `ValidatingWebhookConfiguration`/`MutatingWebhookConfiguration` for pod UPDATE rules | §4.3 |
| Pod `Running` but container crashing / high restart count | Crash / unhealthy | Check status (phase, restart count, container states), then logs | §4.4 + §2 |
| Pod `Running` but not behaving as configured | Manifest error | Recreate with `kubectl apply --validate -f <manifest>` | §4.5 |
| Status shows `Init:N/M` (not completing) | Init container failure | `kubectl describe pod <pod>` — init container logs | §4.6 |
| Pods running, Service gives no response | Service-level issue | Probe from inside the cluster with a busybox pod | §4.7 |
| StatefulSet pods `Unknown`/`Terminating` long-term | StatefulSet-specific | List pods by label, then debug individually | §4.8 |

**Triage principle:** first decide *what layer* is broken — Pod, workload controller (ReplicationController/Deployment/StatefulSet), or Service — before deep-diving.

---

## 2. Investigation methodology (SRE sequence)

Investigate methodically, in this order:

1. **Confirm the pod is actually unhealthy.** Check current status first: phase, restart count, container states. This confirms the failure and shows how often it restarts.
2. **Read the logs** to find the *proximate* cause of the crash (`kubectl logs` for recent output; termination messages for fatal events — see §3.3).
3. **Root-cause from what the logs show.** If logs point to a failure connecting to a **downstream dependency** — e.g. a database connection timeout or authentication failure — the next diagnostic step is to verify the **credentials** the service uses (check the Kubernetes Secret it mounts). Credential verification is part of root-causing, not a formality: auth-style failures in logs are usually configuration/secret problems, not something a restart fixes.
4. **Remediate only after understanding the root cause**, and only with an action appropriate to that cause (see §6 rules).
5. **Report** using the §7 template.

Evidence trail order: `status` → `describe` (events) → `logs` → `termination message` → dependent resources (Secrets/ConfigMaps/Services) → remediation.

---

## 3. Signals reference

### 3.1 Pod status signals
- **Phase** (`Pending`, `Running`, `Succeeded`, `Failed`, `Unknown`) — coarse health.
- **Restart count** — climbing count = crash-looping container (starts, fails, restarted by Kubernetes).
- **Container states** — `Waiting` (with reason e.g. `ImagePullBackOff`), `Running`, `Terminated` (with exit code and reason e.g. `OOMKilled`, `Error`).
- **Init status** — `Init:1/2` means one of two init containers completed; init containers run to completion *before* app containers start, so a stuck init blocks the whole pod.

### 3.2 Events (from `kubectl describe`)
The describe output's Events section carries scheduler messages (why Pending), image pull errors (why Waiting), and lifecycle events. This is usually the fastest single source of truth.

### 3.3 Termination messages
Containers can write fatal-event information to `/dev/termination-log`; Kubernetes surfaces it in the pod's termination state. In most cases this information is also in the general logs. Read it when a container exits and logs don't explain why. Check `lastState.terminated` (exit code, reason) in describe output alongside it.

### 3.4 Config errors that are silently ignored
A typo'd key in a manifest (e.g. `commnd` instead of `command`) is silently ignored — the pod is created but doesn't do what was intended. Detect with `kubectl apply --validate -f <manifest>`, which reports `unknown field: <name>`.

---

## 4. Failure mode playbooks

### 4.1 Pod stays Pending (cannot be scheduled)
Scheduler messages in `kubectl describe pod` state the reason. Common causes:
- **Insufficient resources** — cluster CPU/memory exhausted: delete pods, adjust resource requests, or add nodes.
- **hostPort binding** — a `hostPort` limits scheduling to nodes with that port free; at most one such pod per node. Prefer a Service to expose the pod; only use hostPort when truly required.

### 4.2 Pod stays Waiting (scheduled but can't run)
Most common cause: **failure to pull the image**. Check:
1. Image name spelled correctly?
2. Image actually pushed to the registry?
3. Can it be pulled manually (`docker pull <image>`)?

### 4.3 Pod stuck Terminating
Deletion issued but control plane can't remove the pod object — typically a **finalizer** plus an admission webhook preventing finalizer removal. Check for `ValidatingWebhookConfiguration`/`MutatingWebhookConfiguration` targeting pod UPDATE operations. If third-party: update it, disable UPDATE rules, or report to the provider. If you own it: mutating webhooks must never change immutable fields on UPDATE; validating policies should only apply to new changes so pre-existing violating pods can pass.

### 4.4 Pod crashing / otherwise unhealthy
Once scheduled, debug the running pod:
1. `kubectl describe pod <pod>` — container states, restart counts, exit codes/reasons, events.
2. `kubectl logs <pod>` (and `--previous` for the crashed container's last logs) — proximate cause.
3. Exit code/reason clues: `OOMKilled` = memory limit hit (raise limit or fix leak); non-zero exit with app error = application-level failure.
4. Apply §2 steps 3–4 for downstream-dependency and credential root causes.

### 4.5 Running but not doing what it should
Likely a silently-ignored manifest error. Delete and recreate with `kubectl apply --validate -f <manifest>` to surface unknown/misspelled fields.

### 4.6 Init container problems
- `kubectl get pod <pod>` — `Init:N/M` shows how many init containers completed; a stuck init blocks startup.
- `kubectl describe pod <pod>` — details and logs of the failing init container.

### 4.7 Service not responding
From inside the cluster, run an interactive probe pod:
```
kubectl run -it --rm --restart=Never busybox --image=registry.k8s.io/busybox:1.27.2 sh
```
Then test connectivity from there (DNS name, port). Or run a command in an existing pod: `kubectl exec <POD> -c <CONTAINER> -- <COMMAND>`. This distinguishes Service/networking problems from pod problems.

### 4.8 StatefulSet issues
List the StatefulSet's pods by label: `kubectl get pods -l app.kubernetes.io/name=<MyApp>`. Pods in `Unknown`/`Terminating` for an extended period need StatefulSet-specific deletion handling; otherwise debug individual pods per §4.4.

---

## 5. Evidence-gathering commands

| Command | Evidence it yields |
|---|---|
| `kubectl describe pod <pod>` | States, restart counts, exit codes/reasons, events — the single best first command |
| `kubectl get pod <pod>` | Phase, READY, restarts, age at a glance |
| `kubectl logs <pod> [-c <container>] [--previous]` | Current or previous (crashed) container logs |
| `kubectl exec <pod> -c <c> -- <cmd>` | Live inspection inside a running container |
| `kubectl apply --validate -f <manifest>` | Manifest typos / unknown fields |
| Termination message / `lastState.terminated` | Fatal-event detail when logs are empty |
| Busybox probe pod (§4.7) | In-cluster network/Service perspective |

---

## 6. Remediation decision rules

- **Only remediate after understanding the root cause**, and only when the action matches that cause.
- **A bad credential will not be fixed by a restart.** If logs show auth/connection failures and the Secret is wrong or missing, the fix is the configuration — restart is the wrong action; say so instead.
- **Restart is appropriate** for transient failures (network blip, resource pressure that has since cleared) where recreating the container gives it a clean attempt.
- **Never treat a denial/permission error as transient** — do not retry the same call with different arguments hoping it succeeds; note it and move to the next diagnostic path.
- For scheduling failures (Pending), remediation is capacity/config (resources, hostPort), not restarts. For image failures (Waiting), remediation is the image/registry, not restarts.

---

## 7. Incident summary template

When the investigation is done, report:

1. **What's broken** — the symptom (one line)
2. **What was found at each step** — the evidence trail (status → describe → logs → dependencies)
3. **Root cause** — or best hypothesis if blocked before confirming
4. **What a human should do next** — recommended follow-up actions (config fix, scaling, owner to notify)
