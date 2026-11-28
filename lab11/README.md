# Lab 11: Ship it in a box

Lecture 10's EOD job works on your machine. Tonight it gets a box it can run in **anywhere**: your laptop,
a CI runner, a bank's batch server, a Kubernetes cluster. You'll also give it a neighbour, a small
FX-rates service, run the two together, and lock the job down the way a bank's platform team would.

**Pairs, about 40 minutes.** T1–T4 are the core; T5–T6 make it production-shaped.

## Before you start
You need Docker inside your course container. Check:
```
docker version          # Client AND Server sections
docker info | head -5
```
No Server section? Pull the latest course repo and run **F1 → Dev Containers: Rebuild Container**
(the container now includes docker-in-docker). Local Docker Desktop users can also run the lab in a host terminal.

Check any task with `./lab11/check.sh tN`, or all with `./lab11/check.sh`. The checker regenerates a fresh
copy of the drop, so it doesn't matter what Lecture 10 did to yours.

## Tasks
| Task | Do this | Time |
|---|---|---|
| T1 | **Explore.** `docker run hello-world`. Then start `ubuntu:24.04` interactively as a container named `explorer`, look around (`cat /etc/os-release`, `ps aux`, `whoami`), write `containers are processes` to `/root/notes.txt`, and `exit`. Don't remove it. | 6 min |
| T2 | **Build the rates service.** Finish `lab11/rates-api/Dockerfile` (5 TODOs). Build it as `fintech/rates-api:1.0`, run it with `-p 8080:8080`, then `curl 'localhost:8080/rates?date=2026-12-01'` and read `docker logs`. | 8 min |
| T3 | **Containerize the EOD job.** Finish `lab11/eod/Dockerfile`. Build `fintech/eod:1.0`. Run day 1 and day 2 with the four mounts below. Day 2 must exit 3. | 10 min |
| T4 | **Compose.** In `lab11/compose.yaml`, make `eod` wait for a healthy `rates-api` and give it `RATES_URL`. Bring the API up, run the job, read the USD line in its log. | 8 min |
| T5 | **Harden.** Add the five hardening settings to the `eod` service. Then run the image by hand with `--read-only` and *without* `--tmpfs /tmp`. What breaks, and why? | 5 min |
| T6 | **Prove what you shipped.** Put `fintech/eod:1.0`'s image ID in `lab11/answers/t6.txt`. Look at `docker history fintech/eod:1.0`. | 3 min |

### T1 commands
```
docker run hello-world
docker run -it --name explorer ubuntu:24.04 bash
#   ...inside: cat /etc/os-release; ps aux; whoami; echo 'containers are processes' > /root/notes.txt; exit
docker ps -a
docker start -ai explorer        # it's still there; exit again
```

### T3: running the job container
```
mkdir -p lab11/out/outbound lab11/out/logs
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$PWD/drop:/data/drop:ro" \
  -v "$PWD/lab11/out/outbound:/data/outbound" \
  -v "$PWD/lab11/out/logs:/data/logs" \
  -v "$PWD/lab10/keys:/keys:ro" \
  fintech/eod:1.0 2026-12-01
echo "exit $?"
```
If you did Lecture 10's `cp -f` re-send, your own day 2 now exits 4. The checker uses a fresh copy, where it exits 3.

### T4: compose
```
docker compose -f lab11/compose.yaml up -d --wait rates-api
docker compose -f lab11/compose.yaml run --rm eod 2026-12-01
grep usd_equiv lab11/out/logs/eod_recon_2026-12-01.log
docker compose -f lab11/compose.yaml down
```

## Things that will bite you
- **`localhost` inside a container is the container itself.** A server must listen on `0.0.0.0` to be reachable through `-p`.
- **Bind mounts keep host ownership.** A container running as UID 10001 can't write into a folder you own; that's why we pass `--user "$(id -u):$(id -g)"`.
- **`--read-only` means read-only:** anything that writes (GnuPG, `mktemp`) needs a `tmpfs`.
- **Order your Dockerfile for the cache:** things that change rarely (packages) first, your code last.
- **Never bake secrets into an image.** Anyone who can pull it can read every layer.
- Clean up when you're done: `docker ps -a`, `docker rm explorer`, `docker image prune`, `docker system df`.

## Reading
- Docker documentation: *Get started*, *Dockerfile reference*, *Compose file reference*.
- NIST SP 800-190, *Application Container Security Guide* (2017), sections 3–4.
