# Lecture 11 homework

## X1 · Containerize the morning report (Dockerfile)
Package `morning_report.sh` (Lecture 9/10 homework X1) as `fintech/morning-report:1.0`:
- Base on `debian:bookworm-slim`, non-root user, `ENTRYPOINT` so `docker run ... fintech/morning-report:1.0 2026-12-01` works.
- The drop is mounted read-only at `/data/drop`; logs go to a mounted `/data/logs`.
- It must run with `--read-only --tmpfs /tmp --cap-drop ALL --network none`.
- Hand in the Dockerfile and the exact `docker run` command, plus the output for both days.

## X2 · Container platform memo (one page)
Your bank wants to run the EOD job and the rates service in containers in production. Write a one-page memo for the
head of operations risk covering:
- What changes for **change management**: what exactly gets approved, tested and deployed (hint: image digests).
- Five hardening controls you'd require for every container, and the risk each one reduces (NIST SP 800-190).
- How vulnerabilities in base images get found and fixed (scanning, rebuild cadence, who owns it).
- One thing containers **don't** solve.

## X3 · Practice questions
1. What's the main difference between a container and a virtual machine?
   A. Containers can only run Python B. Containers share the host's kernel; VMs run their own C. VMs start faster D. Containers can't use networking
2. On a MacBook, where do Linux containers actually run with Docker Desktop?
   A. Directly on macOS B. In a Linux virtual machine managed by Docker Desktop C. In Rosetta D. In the browser
3. `docker run -d -p 8080:8080 api` starts, but `curl localhost:8080` gets "connection reset". The app's log says "listening on 127.0.0.1:8080". Fix?
   A. Use `-p 127.0.0.1:8080:8080` B. Restart Docker C. Make the app listen on 0.0.0.0 D. Use port 80
4. Why put `COPY app.py` *after* the `RUN apt-get install` line in a Dockerfile?
   A. So editing app.py doesn't invalidate the cached package layer B. COPY must always be last C. apt-get needs app.py D. It makes the image smaller
5. A container running as UID 10001 gets "Permission denied" writing to a bind-mounted folder you own. Best fix for the lab?
   A. `chmod 777` the folder B. Run the container as root C. Delete the folder D. Run with `--user "$(id -u):$(id -g)"`
6. What does `docker run --rm fintech/eod:1.0 2026-12-02; echo $?` print last, for the unmodified day-2 drop?
   A. 0 B. 1 C. 3 D. 125
7. In compose, how does the `eod` service reach `rates-api`?
   A. By the service name, `http://rates-api:8080` B. Only via `localhost:8080` C. By the container's IP, hard-coded D. It can't; compose isolates services
8. Which is the strongest evidence of exactly what was deployed to production?
   A. The tag `fintech/eod:latest` B. The Git branch name C. The image digest (`sha256:...`) D. The Dockerfile
9. Where should the GPG private key or an API token live for a containerized job?
   A. In the image, under /app B. In a secret store, injected at run time C. In the Dockerfile as an ENV D. In the compose file
10. Which setting stops a process in the container from gaining new privileges (for example through setuid binaries)?
   A. `--read-only` B. `--memory 256m` C. `--network none` D. `--security-opt no-new-privileges`
