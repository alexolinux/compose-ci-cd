# Compose CI/CD - Personal Lab

A multi-architecture (`amd64`/`arm64`) personal development and CI/CD environment built with Docker Compose, tuned for stability and low maintenance on a **Raspberry Pi 5 (8 GB / DietPi)** and standard Linux hosts.

## Services

### Default Stack (`docker compose up -d`)

* **[code-server](https://github.com/coder/code-server)**: VS Code in the browser with DevOps tooling.
  * Pre-installed: **Terraform**, **kubectl**, **Helm**, **AWS CLI v2**, **GitHub CLI (`gh`)**, **Zsh**, **Vim**.
  * Runs non-root using your `HOST_UID:HOST_GID`.
  * Persistent named volumes for config, Git identity, GitHub CLI auth, SSH keys, and extensions (survives restarts and rebuilds without root-owned host directories).
  * Idempotent startup wrapper (`code-server/init-dev.sh`) seeds default Git config and Pi-friendly VS Code watcher exclusions only once, never overwriting user edits.
  * Guardrails: `mem_limit`/`memswap_limit` (`3g`), `NODE_OPTIONS=--max-old-space-size=1536`, `cpus: 3.0`, `cpu_shares: 1024`, `init: true`, `pids_limit: 512`, `/healthz` healthcheck, log rotation (`10m × 3`).
* **[Jenkins](https://www.jenkins.io/doc/book/installing/docker/)**: Continuous Integration server (`slim-jdk25`).
  * Same DevOps toolset as `code-server`, plus Docker CLI with dynamic `DOCKER_GID` socket access (`group_add`).
  * External persistent volume (`jenkins_home`) protected from accidental `docker compose down -v`.
  * Guardrails: `mem_limit`/`memswap_limit` (`2g`), tuned `JAVA_OPTS` (`-XX:MaxRAMPercentage=60.0`), `cpus: 2.5`, `cpu_shares: 512`, `pids_limit: 512`, `/login` healthcheck, log rotation (`10m × 3`).

### Optional Profile (`--profile git`)

* **[Gitea](https://docs.gitea.com/installation/install-with-docker-rootless)**: Lightweight self-hosted Git server (`gitea/gitea:latest-rootless`).
  * Runs rootless (`1000:1000`) with **SQLite3** and internal SSH on port `2222`.
  * Named volumes (`gitea_data`, `gitea_config`) on the shared `dev` network (`http://gitea:3000`).
  * Guardrails: `mem_limit`/`memswap_limit` (`512m`), `cpus: 1.0`, `cpu_shares: 256`, `pids_limit: 256`, `/api/healthz` healthcheck, log rotation (`10m × 3`).

> **Why `mem_limit == memswap_limit`?** Setting only `mem_limit` still allows swap thrashing, which can freeze a Raspberry Pi. Matching `memswap_limit` ensures a runaway container is killed cleanly without hanging the host.

## Project Structure

```text
.
├── code-server/
│   ├── Dockerfile           # code-server image + DevOps CLIs + gh + Zsh
│   └── init-dev.sh          # Idempotent persistent config bootstrap
├── jenkins/
│   └── Dockerfile           # Jenkins slim-jdk25 + DevOps CLIs + Docker CLI
├── docker-compose.yml       # Main stack (code-server, jenkins, optional gitea)
├── env_template             # Environment variable template
├── git-compose.yml          # Legacy standalone Gitea compose file
├── OPTIMIZATION.md          # Optimization notes
└── README.md
```

## Quick Start

### 1. Configure `.env`

Copy the template and fill in the required values:

```bash
cp env_template .env
```

Required variables (Compose fails fast if missing):

| Variable | Example | Notes |
| :--- | :--- | :--- |
| `ARCH` | `arm64` or `amd64` | Strictly validated during build |
| `TF_VERSION` | `1.17.3` | Optional `v` prefix is normalized |
| `KUBECTL_VERSION` | `v1.38.0` | Use **`v1.x.y`** binary releases (not Go module `v0.x.y` tags) |
| `HELM_VERSION` | `v4.3.3` | Optional `v` prefix is normalized |
| `AWS_CLI_VERSION` | `2.44.10` | Optional `v` prefix is normalized |
| `CODE_PORT` | `8081` | Host port for `code-server` |
| `JENKINS_PORT` | `8008` | Host port for `jenkins` |

Helpful defaults / host variables:

```bash
HOST_UID=$(id -u)                              # default: 1000
HOST_GID=$(id -g)                              # default: 1000
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) # default: 999
USER_NAME="coder"                              # internal code-server user
GIT_USER_NAME="Your Name"                      # seeded once into ~/.config/git/config
GIT_USER_EMAIL="you@example.com"               # seeded once into ~/.config/git/config
```

> Changing `USER_NAME`, `HOST_UID`, or `HOST_GID` requires rebuilding `code-server` (`docker compose build code-server`).

### 2. Create Required External Volume & Workspace

```bash
docker volume create jenkins_home
mkdir -p ~/workspace
```

All `code-server` and `gitea` internal state volumes are created automatically by Docker with matching ownership — no `sudo` or manual `chown` required.

### 3. Build and Start

```bash
# Default stack (code-server + jenkins)
docker compose up -d --build

# Default stack + optional Gitea
docker compose --profile git up -d --build

# Start only Gitea (when the rest is already running)
docker compose --profile git up -d gitea
```

### 4. One-Time GitHub Setup (Inside `code-server`)

Inside the `code-server` terminal, authenticate once — credentials persist in the `code_server_gh` and `code_server_git` named volumes across restarts and rebuilds:

```bash
gh auth login && gh auth setup-git
```

Alternatively, generate or place a dedicated SSH key in `~/.ssh` (persisted in the writable `code_server_ssh` volume).

## Persistence Summary

| Volume / Mount | Service | Purpose |
| :--- | :--- | :--- |
| `jenkins_home` *(external)* | `jenkins` | Jobs, plugins, credentials |
| `code_server_config` | `code-server` | `~/.config/code-server` |
| `code_server_git` | `code-server` | `~/.config/git` (identity, credential helper) |
| `code_server_gh` | `code-server` | `~/.config/gh` (GitHub CLI auth) |
| `code_server_ssh` | `code-server` | `~/.ssh` (keys, `known_hosts`) |
| `code_server_data` | `code-server` | `~/.local/share/code-server` (extensions, settings, state) |
| `${WORKSPACE}` *(bind)* | `code-server` | Project source directories |
| `gitea_data` *(profile: `git`)* | `gitea` | Repositories, SQLite DB |
| `gitea_config` *(profile: `git`)* | `gitea` | Gitea configuration |

---

## Author

Alex Mendes — [LinkedIn](https://www.linkedin.com/in/mendesalex/)
