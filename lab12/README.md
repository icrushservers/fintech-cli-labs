# Lab 12: Run it on a cluster

Lecture 11 put the rates service and the EOD job in containers and ran them with Compose on one machine.
Tonight they move to **Kubernetes**: the rates service as a self-healing, scalable Deployment, the EOD job as
a Job that respects Lecture 10's exit codes, and the 06:40 schedule as a CronJob, all in a namespace locked
down to the "restricted" security standard.

**Pairs, about 40 minutes.** You edit the YAML files in `lab12/k8s/` (TODOs) and run `kubectl`.
Check a task with `./lab12/check.sh tN`, or all with `./lab12/check.sh`.

## Before you start
You need the course container with Docker **and** Kubernetes tools. Check:
```
docker version --format '{{.Server.Version}}'
kubectl version --client
minikube version
```
Missing? Pull the latest course repo and **F1 → Dev Containers: Rebuild Container**.
In a Codespace, a **4-core** machine is strongly recommended for this lab (Code → Codespaces → ⋯ → Change machine type).

## Tasks
| Task | Do this | Time |
|---|---|---|
| T1 | **Start the cluster.** Start minikube, look at the node and the system pods, finish and apply `00-namespace.yaml`, make `fintech` your default namespace, load the images. | 6 min |
| T2 | **Deploy the rates service.** Finish `10-rates-api.yaml` (3 TODOs), apply it, watch the pods start, call it through a port-forward. | 8 min |
| T3 | **Self-healing, scaling, rollouts.** Delete a pod and watch it come back. Scale to 3. Release 1.1, then release a broken 9.9, see that nothing breaks, and roll back. | 8 min |
| T4 | **Config and secrets.** Load the drop as ConfigMaps and the partner key as a Secret, then finish `20-eod-config.yaml`. | 6 min |
| T5 | **Batch jobs.** Finish `30-eod-jobs.yaml` (podFailurePolicy), apply it: day 1 completes, day 2 fails **once** and stops. | 8 min |
| T6 | **Schedule it.** Finish `40-eod-cronjob.yaml`, apply it, and trigger a run now. | 4 min |

### T1
```
minikube start --driver=docker --cpus=2 --memory=3g      # first time: a few minutes
kubectl get nodes
kubectl get pods -A                     # the control plane runs as pods too
$EDITOR lab12/k8s/00-namespace.yaml     # TODO
kubectl apply -f lab12/k8s/00-namespace.yaml
kubectl config set-context --current --namespace=fintech
./lab12/setup-images.sh                 # builds Lecture 11's images and loads them into the cluster
```

### T2
```
kubectl apply -f lab12/k8s/10-rates-api.yaml
kubectl get pods -w                     # Ctrl-C when both are Running and READY 1/1
kubectl port-forward svc/rates-api 8080:80 &
curl 'localhost:8080/rates?date=2026-12-01'
kubectl logs -l app=rates-api --tail=3
```
Pods never appear? `kubectl get deploy` shows `0/2`? Run `kubectl describe rs` or `kubectl get events`.
The namespace's restricted policy **rejects** pods without the T2c securityContext. That's the policy working.

### T3
```
kubectl get pods
kubectl delete pod <one-of-the-rates-api-pods>       # then: kubectl get pods (a new one appears)
kubectl scale deploy/rates-api --replicas=3
kubectl set image deploy/rates-api api=fintech/rates-api:1.1
kubectl rollout status deploy/rates-api
kubectl set image deploy/rates-api api=fintech/rates-api:9.9   # a release that doesn't exist
kubectl get pods                         # ImagePullBackOff on the new pod, the old 3 still Running
curl 'localhost:8080/rates?date=2026-12-01'                     # still answers
kubectl rollout undo deploy/rates-api
kubectl rollout history deploy/rates-api
```
If your port-forward stopped when its pod was deleted, start it again.

### T4
```
./lab12/make-drop-configmaps.sh          # fresh drop for both days + Secret partner-key
kubectl describe configmap drop-2026-12-01 | head -20
kubectl get secret partner-key -o jsonpath='{.data}' | head -c 80; echo    # base64 is NOT encryption
$EDITOR lab12/k8s/20-eod-config.yaml     # TODO
kubectl apply -f lab12/k8s/20-eod-config.yaml
```

### T5
```
$EDITOR lab12/k8s/30-eod-jobs.yaml       # TODO
kubectl apply -f lab12/k8s/30-eod-jobs.yaml
kubectl get jobs -w                      # eod-day1 Complete; eod-day2 Failed
kubectl logs job/eod-day1
kubectl describe job eod-day2 | grep -A3 Conditions
kubectl get pods -l job-name=eod-day2    # one pod, not four
```
Jobs can't be edited once created: `kubectl delete -f lab12/k8s/30-eod-jobs.yaml`, fix, apply again.

### T6
```
$EDITOR lab12/k8s/40-eod-cronjob.yaml    # TODO
kubectl apply -f lab12/k8s/40-eod-cronjob.yaml
kubectl get cronjob eod-recon
kubectl create job eod-manual --from=cronjob/eod-recon
kubectl get jobs; kubectl logs job/eod-manual
```

## Clean up
```
kubectl delete namespace fintech         # everything in it goes too
minikube stop                            # or: minikube delete (frees the disk space)
```

## Things that will bite you
- **YAML indentation is meaning.** Two spaces off and a field silently lands in the wrong place.
- **Labels connect things:** the Service finds pods by `app: rates-api`; the Deployment's selector must match its template.
- **Check a file before applying it:** `kubectl apply --dry-run=server -f FILE` asks the cluster to validate it (and the restricted policy) without creating anything.
- **`kubectl apply` is declarative:** you describe the desired state; Kubernetes works to make it true.
- **Secrets are only base64-encoded.** Anyone who can read them can decode them; restrict access with RBAC.
- **Pods are cattle, not pets:** they get new names and IPs. Talk to the Service, never to a pod.

## Reading
- Kubernetes documentation: *Concepts → Overview*, *Workloads* (Deployments, Jobs, CronJobs), *Services*, *Configuration*.
- Burns, Beda, Hightower and Evenson, *Kubernetes: Up and Running*, 3rd ed. (O'Reilly, 2022): the chapters on Pods, Services, Deployments, Jobs, and ConfigMaps and Secrets.
- NSA/CISA, *Kubernetes Hardening Guide* (v1.2, 2022): pod security, network separation, authentication.
