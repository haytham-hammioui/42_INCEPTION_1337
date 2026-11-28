*This project has been created as part of the 42 curriculum by hhammiou.*

# Inception

## Description

Inception is a system-administration project in which a small web infrastructure is deployed inside a virtual machine using Docker Compose. Its goal is to understand containerization, service isolation, networking, persistent storage, TLS, and secure configuration.

The **mandatory stack** comprises three services, each built with its own Dockerfile using **Debian Bookworm** as the base image:

- **NGINX:** the sole publicly exposed service, accepting HTTPS on port **443** with TLS **1.2/1.3**.
- **WordPress + PHP-FPM:** serves the WordPress application via FastCGI on the internal port **9000**. It does not contain NGINX.
- **MariaDB:** stores the WordPress database on the internal port **3306**. It does not contain NGINX.

Traffic follows this path:

```text
Browser -- HTTPS :443 --> NGINX -- FastCGI :9000 --> WordPress/PHP-FPM
                                                      |
                                                      +-- MySQL :3306 --> MariaDB
```

The services communicate over a dedicated Docker bridge network. WordPress files and MariaDB data are persisted using **two Docker named volumes** backed by directories under `/home/hhammiou/data/`. Only NGINX publishes a host port **for the mandatory stack**; optional bonus web services and FTPS publish separate ports.

### Project sources

```text
.
├── Makefile
├── README.md
├── USER_DOC.md
├── DEV_DOC.md
├── srcs/
│   ├── .env                         # local configuration; not committed
│   ├── docker-compose.yml
│   └── requirements/
│       ├── mariadb/
│       │   ├── Dockerfile
│       │   └── tools/start_mariadb.sh
│       ├── wordpress/
│       │   ├── Dockerfile
│       │   └── tools/start_wordpress.sh
│       ├── nginx/
│       │   ├── Dockerfile
│       │   ├── conf/nginx.conf
│       │   └── tools/start_nginx.sh
│       └── bonus/
│           ├── redis/                 # Redis object cache
│           ├── ftp/                   # FTPS / WordPress file access
│           ├── static_website/        # Lighttpd + HTML/CSS/JS portfolio
│           ├── adminer/               # PHP database UI
│           └── portainer/             # Docker management UI
└── secrets/                         # local secret files; not committed
```

The **Makefile** provides build, startup, shutdown, status and cleanup commands. **Docker Compose** declares services, the network, volumes, environment settings and file-backed secrets. **Dockerfiles** build the mandatory service images and optional bonus images. **Entrypoint scripts**, where needed, initialize a service and launch its main process in the foreground.

### Main design choices

- Debian Bookworm for a consistent and understandable base environment.
- One service per container, with its own Dockerfile; use an entrypoint script only when initialization requires one.
- A private Docker bridge network for service-name resolution (`nginx`, `wordpress`, `mariadb`).
- NGINX as the only public entry point to the **mandatory website**; the database and PHP-FPM have no published host ports. Bonuses publish separate, documented endpoints.
- TLS 1.2 and 1.3 on the HTTPS server; a self-signed development certificate is generated when NGINX starts.
- Named volumes configured with the local volume driver and host-backed directories for persistence.
- File-backed Docker Compose secrets for passwords instead of putting passwords in Dockerfiles or environment variables.
- `restart: unless-stopped` so Docker restarts a service after an unexpected process failure.

### Required comparisons

| Topic | Comparison | Choice in Inception |
|---|---|---|
| **Virtual Machines vs Docker** | A VM virtualizes a complete machine with its own guest OS/kernel. Docker containers share their host kernel while isolating processes and resources; they are typically lighter and faster to start. | Run Docker **inside a Debian VM** to satisfy the project environment while isolating each application in a container. |
| **Secrets vs Environment Variables** | Environment variables are convenient for non-sensitive configuration but may be visible through container/process inspection. File-backed secrets supply credentials as mounted files, avoiding password values in environment settings. Secrets still require careful filesystem permissions. | Non-sensitive WordPress settings in `.env`; passwords in `/run/secrets/` inside the relevant containers. |
| **Docker Network vs Host Network** | A user-defined bridge network isolates container traffic and provides service-name DNS resolution. Host networking shares the host's network namespace, reducing isolation and bypassing normal port-publishing boundaries. | Use a dedicated bridge network; publish only NGINX port 443 for the mandatory stack; publish independent bonus endpoints when enabled. |
| **Docker Volumes vs Bind Mounts** | A standard named volume is managed by Docker; a bind mount maps an explicitly chosen host path. The local volume driver can also configure a **named volume backed by a specific host directory**. | Two named volumes with `driver_opts` pointing to `/home/hhammiou/data/mariadb` and `/home/hhammiou/data/wordpress`. |

## Bonus services (five implemented)

The bonus services are separate containers attached to the Compose network. They supplement the mandatory stack rather than replacing it.

| Bonus | Purpose | Access on the Docker host |
|---|---|---|
| **Redis** | WordPress object cache | Internal `redis:6379`; no published host port |
| **FTP (FTPS)** | Encrypted file transfers to the shared WordPress files | TCP `21` and passive TCP `21100–21110` |
| **Static website** | Personal HTML/CSS/JS portfolio hosted by Lighttpd | `http://localhost:8080` |
| **Adminer** | Browser-based MariaDB administration | `http://127.0.0.1:8081` (loopback published) |
| **Portainer** | Docker container/image/network/volume management | `https://127.0.0.1:9443` (loopback published) |

The static website contains a portfolio and links to [GitHub](https://github.com/haytham-hammioui) and [LinkedIn](https://www.linkedin.com/in/haytham-hammioui09/). Adminer connects to database hostname `mariadb`, **not** `localhost`; Portainer connects to the local Docker Engine using the Docker socket.

Portainer and Adminer were run successfully during development, including the Portainer container dashboard. The final evaluation must still verify everything works after a fresh build in the Debian VM. For setup and demonstration details, see [USER_DOC.md](USER_DOC.md) and [DEV_DOC.md](DEV_DOC.md).

## Instructions

### Prerequisites

- A Debian-based Linux virtual machine with Docker Engine, Docker Compose V2 plugin and GNU Make installed.
- A user permitted to execute Docker commands.
- Sufficient resources to run the VM and all enabled containers.
- This repository checked out inside the VM.

### 1. Prepare configuration

Create `srcs/.env` containing **non-secret** values:

```dotenv
WP_URL=https://hhammiou.42.fr
WP_TITLE=Inception
WP_ADMIN_USER=omerta
WP_ADMIN_EMAIL=omerta@example.com
WP_USER=haytham
WP_USER_EMAIL=haytham@example.com
```

Create the files `secrets/db_password.txt`, `secrets/wp_admin_password.txt`, `secrets/wp_user_password.txt` and, when FTP is enabled, `secrets/ftp_password.txt`, each containing a different, nonempty password. Do **not** commit them. For the current MariaDB startup script, the database password is restricted to letters, digits and `_@%+=.,:-`; choose a strong unique password within those characters. See [DEV_DOC.md](DEV_DOC.md) for safe file creation and permissions.

Create the persistent directories:

```bash
mkdir -p /home/hhammiou/data/mariadb /home/hhammiou/data/wordpress
```

The paths in the Compose file are configured for `hhammiou`. **If your VM uses a different login, update the host-backed volume paths, WordPress domain and related configuration consistently before deploying.**

Inside the VM, ensure the domain points to the VM's local HTTPS endpoint; for example, add `127.0.0.1 hhammiou.42.fr` to the VM's `/etc/hosts` when browsing from that same VM. If accessing from another machine, configure DNS or the appropriate host/VM port forwarding and hosts mapping instead.

### 2. Validate and launch

From the project root:

```bash
make config
make
make status
```

`make` builds and starts the configured stack (three mandatory containers plus five bonus containers in the current setup). Open `https://hhammiou.42.fr` in a browser that can reach the VM, and visit `https://hhammiou.42.fr/wp-admin/` to log in. A browser warning is expected for the self-signed certificate in this local environment.

### 3. Operate the stack

```bash
make status          # Show containers
make logs            # Follow service logs (Ctrl+C to exit)
make stop            # Stop containers without deleting persistent data
make start           # Start stopped containers
make down            # Remove Compose containers; preserve named-volume data
make up              # Build/start as defined by the Makefile
```

For troubleshooting, use `docker compose -f srcs/docker-compose.yml ...` from the project root. Running plain `docker compose` in the root may fail because the Compose file is under `srcs/`.

**Warning:** `make fclean CONFIRM=YES` is intentionally destructive and removes the project volumes and stored data. Do not use it if you want to preserve your WordPress site.

For detailed usage, credentials, and diagnostics, see [USER_DOC.md](USER_DOC.md). For the build configuration and persistence implementation, see [DEV_DOC.md](DEV_DOC.md).

## Resources

### Documentation and references

- [Docker overview](https://docs.docker.com/get-started/docker-overview/)
- [Docker Compose documentation](https://docs.docker.com/compose/)
- [Docker networking](https://docs.docker.com/engine/network/)
- [Docker volumes](https://docs.docker.com/engine/storage/volumes/)
- [Docker Compose secrets](https://docs.docker.com/compose/how-tos/use-secrets/)
- [NGINX documentation](https://nginx.org/en/docs/)
- [PHP-FPM documentation](https://www.php.net/manual/en/install.fpm.php)
- [MariaDB documentation](https://mariadb.com/docs/)
- [WordPress developer resources](https://developer.wordpress.org/)
- [WP-CLI documentation](https://make.wordpress.org/cli/handbook/)

### AI usage

AI assistance was used as a **learning and review aid** while developing the project: explaining Docker/Compose concepts and PID 1, walking through networking/volumes/secrets, reviewing entrypoint scripts, suggesting debugging commands, and checking TLS, database health, and restart behavior. AI also helped structure the project documentation. Mandatory components were exercised during development with builds, Docker inspection, HTTP/TLS tests and WordPress database checks. Bonus container status, Adminer HTTP responses and Portainer UI access were checked on the development Docker host; a clean-VM verification is still required before final evaluation. All generated suggestions should be understood and validated before submission.
