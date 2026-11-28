# Lecture 12 homework

## X1 · Ready for market open (YAML)
Payment and pricing traffic spikes at 08:30 CT. Make `rates-api` ready for it:
- A **HorizontalPodAutoscaler**: 2 to 6 replicas, target 70% CPU. Enable metrics first: `minikube addons enable metrics-server`.
- A **PodDisruptionBudget** that keeps at least 2 pods running during node maintenance.
- Hand in both YAML files and the output of `kubectl get hpa,pdb -n fintech`.
- Two sentences: why does the PDB matter for a bank's change window?

## X2 · Should we run the EOD platform on Kubernetes? (one-page memo)
Write to the head of technology risk:
- What Kubernetes gives the EOD job and the rates service (self-healing, rollouts, scheduling, policy) and what it costs (complexity, skills, cluster upkeep).
- Managed (EKS, AKS, GKE) or self-run (for example OpenShift on-premises): one argument for each.
- Five controls you'd require, mapped to a risk: Pod Security Standards, RBAC, NetworkPolicy, secrets encryption at rest, audit logging (NSA/CISA Hardening Guide).
- How change management works with GitOps and image digests (Lecture 11).

## X3 · Practice questions
1. In Kubernetes, what is a Pod?
   A. A physical server B. A YAML file C. The smallest deployable unit: one or more containers that share a network and storage D. A cluster of nodes
2. You `kubectl delete` one pod of a Deployment with 3 replicas. What happens?
   A. The Deployment's controller creates a replacement so there are 3 again B. The Deployment is deleted C. Nothing until you re-apply the YAML D. All 3 pods restart
3. How does the EOD Job reach the rates service inside the cluster?
   A. Through the pod's IP address, hard-coded B. Through `localhost:8080` C. Through the node's IP D. Through the Service's DNS name, `http://rates-api`
4. A new release uses an image tag that doesn't exist. With `maxUnavailable: 0`, what do customers see?
   A. An outage until someone fixes it B. Nothing: the old pods keep serving while the new pod fails to pull C. Half the requests fail D. The cluster rolls back automatically and deletes the Deployment
5. Which object runs the EOD job at 06:40 Central time on weekdays?
   A. A Deployment with replicas: 1 B. A CronJob with `schedule: "40 6 * * 1-5"` and `timeZone: America/Chicago` C. A Service D. A ConfigMap
6. Why does `eod-day2` fail once instead of retrying up to `backoffLimit`?
   A. Jobs never retry B. The image is broken C. The node ran out of memory D. A podFailurePolicy rule fails the Job on exit code 3: retrying can't fix bad input
7. What does labelling a namespace `pod-security.kubernetes.io/enforce: restricted` do?
   A. Rejects pods that run as root, allow privilege escalation, or keep Linux capabilities B. Encrypts all Secrets C. Blocks network traffic D. Limits CPU
8. What's true about a Kubernetes Secret by default?
   A. It's encrypted with the user's password B. Only the API server can read it C. Its values are base64-encoded, not encrypted: protect it with RBAC and encryption at rest D. It can't be mounted into pods
9. Which component stores the cluster's desired state?
   A. kubelet B. kube-proxy C. The container runtime D. etcd (through the API server)
10. A readiness probe fails on one pod. What does Kubernetes do?
   A. Stops sending it traffic from the Service until it's ready again B. Deletes the Deployment C. Restarts the node D. Nothing
