# Pod Investigation Knowledge (extracted from pod-investigator project)

Domain knowledge for investigating unhealthy Kubernetes pods. Extracted from the
`pod-investigator` project's SRE agent material — knowledge only; procedural
instructions and tool definitions are kept separately in the prompt section.

## Pod health signals

- A pod's **phase**, **restart count**, and **container states** (from status) are the first indicators of an unhealthy pod — check these before anything else to confirm the pod is actually failing and to see how many times it has restarted.
- A high or climbing restart count on a container indicates it is crash-looping: the container starts, fails, and is restarted by Kubernetes.

## Root-causing from logs

- The pod's recent logs contain the proximate cause of a crash — read them to find why the container exits.
- When logs show a failure connecting to a **downstream dependency** — for example a database connection timeout or an authentication failure — the next diagnostic step is to verify that the **credentials** the service is using are correct (check the relevant Kubernetes Secret).
- Credential verification is part of root-causing, not a formality: an auth-style failure in logs is usually a configuration/secret problem, not a crash the restart will fix.

## Remediation judgment

- Only take a remediating action (such as restarting the pod so its Deployment recreates it) **after** understanding the root cause, and only when restarting is actually appropriate for that cause.
- A **bad credential will not be fixed by a restart** — in that case the correct action is to fix the Secret/configuration and say so, not to restart.
- Restarting is appropriate for transient failures (network blips, resource pressure that has since cleared), not for deterministic configuration errors.

## Incident reporting

A finished investigation should produce a concise incident summary containing:

1. **What's broken** — the symptom
2. **What was found in each step** — the evidence trail
3. **The root cause** — or the best hypothesis if blocked before confirming it
4. **What a human should do next** — recommended follow-up actions
