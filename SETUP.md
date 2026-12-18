# Setting up the course Linux environment

Do this **before Lecture 9**. You need one of the three options below; all three give you the same
Ubuntu 24.04 environment with GNU tools and the Dallas time zone.

| Option | You need | Best for |
|---|---|---|
| **A. GitHub Codespaces** | A browser and a GitHub account | Any laptop, including low-memory ones |
| **B. Windows** | Windows 10/11, 8 GB RAM (16 GB comfortable) | Working offline on Windows |
| **C. macOS** | Apple silicon or Intel Mac, 8 GB RAM | Working offline on a Mac |

Options B and C download about 1.5 GB the first time and use about 5 GB of disk once Labs 11 and 12 have run, so do
the first build at home on a fast connection (about 5 minutes), not on café or campus Wi-Fi, and have 10 GB free.

When it works, the terminal prints `Ready.` and this command shows Linux, bash and Central time:
```
uname -sr; echo $SHELL; date
```

## A. GitHub Codespaces (no install)
1. Open the course repository on GitHub → **Code** → **Codespaces** → **Create codespace on main**.
2. Wait for the terminal to print `Ready.` (the first build takes a few minutes).
Personal GitHub accounts include a monthly free allowance; stop the codespace when you're done.

## B. Windows
1. Install **VS Code**, then two extensions by Microsoft: **Dev Containers** (`ms-vscode-remote.remote-containers`)
   and **WSL** (`ms-vscode-remote.remote-wsl`).
2. Open **PowerShell as Administrator** and run `wsl --install`, then reboot. When Ubuntu opens, create a Linux user name and password.
   - If it fails: turn on virtualization (Intel VT-x / AMD-V) in your BIOS/UEFI settings.
3. Install **Docker Desktop**. Keep **Use the WSL 2 based engine** on (the default). Docker Desktop is free for students and educators.
   Check it from the **Ubuntu** terminal: `docker version` must show a **Server** section. If it doesn't, turn on
   Docker Desktop → Settings → Resources → **WSL integration** for Ubuntu.
4. In the **Ubuntu** terminal (not PowerShell), sign in to GitHub and clone **your own copy** of the repository (the one
   you made with **Use this template**) into your Linux home folder:
   ```
   sudo apt update && sudo apt install -y gh
   gh auth login        # GitHub.com, HTTPS, "Login with a web browser"
   cd ~
   gh repo clone <your-user-name>/fintech-cli-labs
   cd fintech-cli-labs
   code .
   ```
   Keep the files in the Linux filesystem (`~`), not under `/mnt/c`: it works there, but much more slowly.
5. In VS Code press **F1** → **Dev Containers: Reopen in Container**. Wait for `Ready.`

## C. macOS
1. Install **VS Code**, then the **Dev Containers** extension.
2. Install **Docker Desktop for Mac**: pick the **Apple silicon** or **Intel** download to match your Mac ( → About This Mac). Free for students and educators.
   Alternatives that also work with Dev Containers: **OrbStack** (free for personal use) or **Colima** (open source).
3. Docker Desktop → Settings → Resources: give it **4 GB** of memory or more.
4. Clone **your own copy**: in VS Code press **F1** → **Git: Clone** → **Clone from GitHub**, sign in to GitHub in the
   browser when asked, pick `<your-user-name>/fintech-cli-labs`, save it in your home folder, and open it.
5. **F1** → **Dev Containers: Reopen in Container**. Wait for `Ready.`

Inside the container you have GNU tools. Your Mac's own Terminal uses BSD versions of `sed`, `date`, `stat` and others;
see the "GNU vs BSD" slide in Lecture 9 if you work outside the container.

### What about Apple's `container` tool?
macOS 26 on Apple silicon can run Linux containers natively with Apple's open-source `container` tool (version 1.0, June 2026),
which starts a lightweight VM for each container. It runs standard images, but it doesn't implement the Docker API that
VS Code Dev Containers uses, so it **isn't supported for this course yet**. Try it at home if you're curious:
```
container system start
container run --rm alpine echo hello
```

## Troubleshooting
| Problem | Try |
|---|---|
| "Docker is not running" | Start Docker Desktop and wait for the whale icon to settle |
| Build hangs or fails on a slow network | Use the Codespace (option A) |
| Laptop runs out of memory | Close other apps, or use the Codespace. Windows: WSL gets half your memory by default (`.wslconfig` changes it). Mac: Docker Desktop → Settings → Resources |
| `Ready.` never appears | F1 → Dev Containers: Rebuild Container |
