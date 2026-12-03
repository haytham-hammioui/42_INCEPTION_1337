*This project has been created as part of the 42 curriculum by **hhammiou**.*

<div align="center">

# 🐳 INCEPTION — 42 / 1337

**Build a complete Dockerized WordPress infrastructure from custom service images.**

![42 School](https://img.shields.io/badge/42%20Network-1337-111827?style=flat-square)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=flat-square&logo=docker&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Linux%20%2F%20Debian-334155?style=flat-square&logo=debian&logoColor=white)
![Services](https://img.shields.io/badge/Services-8-0891b2?style=flat-square)
![Bonuses](https://img.shields.io/badge/Bonuses-5-16a34a?style=flat-square)

**[🗺️ Roadmap](docs/Roadmap.md)** · **[📘 Learning notes](docs/learn/)** · **[📂 Docs index](docs/README.md)** · **[🐳 Implementation](inception/)** · **[🧪 Defense guide](docs/DEFENSE_GUIDE.md)**

</div>

---

## 📌 What is Inception?

**Inception** is a system-administration project in the **42 / 1337 curriculum**. The goal is to deploy a web infrastructure inside a virtual machine, with **one service per container** and orchestration through **Docker Compose**.

This repository is organized for **two types of readers**:

- **Learners:** begin with [`docs/Roadmap.md`](docs/Roadmap.md) and browse the [`docs/learn/`](docs/learn/) directory for study material.
- **Builders:** examine [`inception/`](inception/) for Dockerfiles, configuration files, startup scripts and operating instructions.

The implementation contains **3 mandatory services** and **5 bonus services**. It is a **local learning/evaluation setup**, not a production-ready deployment.

## 🧭 Architecture

![Inception Docker architecture](assets/architecture.svg)

**Read the core flow:**

1. Your browser opens `https://hhammiou.42.fr` → the VM forwards **HTTPS port 443** to **NGINX**.
2. NGINX terminates TLS and sends PHP requests to **WordPress + PHP-FPM** using **FastCGI on port 9000**.
3. WordPress accesses **MariaDB** over the Docker bridge network on **port 3306**.
4. **Redis** caches WordPress objects in memory on internal port **6379**.
5. **FTP/FTPS** and WordPress share the `wordpress_data` volume; **Adminer** talks to MariaDB; **Portainer** manages Docker through the local Docker socket; **Lighttpd** serves a separate static portfolio.

> Docker Compose creates a user-defined bridge network called `inception` (typically `srcs_inception` at runtime). Containers resolve each other by service name, e.g. `mariadb` and `redis`, instead of hardcoding IP addresses.

### Services at a glance

| Group | Service | Role | Host access |
|---|---|---|---|
| Mandatory | **NGINX** | HTTPS/TLS web entry point | `https://hhammiou.42.fr` → `443` |
| Mandatory | **WordPress + PHP-FPM** | PHP application | Internal `wordpress:9000` |
| Mandatory | **MariaDB** | WordPress database | Internal `mariadb:3306` |
| Bonus | **Redis** | WordPress object cache | Internal `redis:6379` |
| Bonus | **FTP / FTPS** | Encrypted file transfer into WordPress storage | `21` + passive ports `21100–21110` |
| Bonus | **Lighttpd** | Static HTML/CSS/JavaScript portfolio | `http://localhost:8080` |
| Bonus | **Adminer** | Browser-based MariaDB management | `http://127.0.0.1:8081` |
| Bonus | **Portainer** | Docker administration dashboard | `https://127.0.0.1:9443` |

`localhost` in these URLs means the **machine running Docker** (the Debian VM). If your browser is on another machine, VM port forwarding and hostname resolution must be configured. The current Compose configuration binds **Adminer and Portainer to `127.0.0.1`** on that machine.

## 📁 Repository structure

```text
42_INCEPTION_1337/
├── README.md                 # You are here
├── assets/
│   ├── architecture.svg      # Source-friendly vector diagram
│   └── architecture.png      # PNG version of the same diagram
├── docs/
│   ├── README.md             # Index of the learning and evaluation docs
│   ├── Roadmap.md            # Day-by-day learning path (your existing file)
│   ├── learn/                # Notes organized around the roadmap
│   └── DEFENSE_GUIDE.md      # Real tests + how to change service ports
└── inception/                # Runnable Docker Compose project
    ├── Makefile
    ├── README.md
    ├── USER_DOC.md
    ├── DEV_DOC.md
    ├── srcs/
    │   ├── docker-compose.yml
    │   └── requirements/
    │       ├── nginx/
    │       ├── wordpress/
    │       ├── mariadb/
    │       └── bonus/
    │           ├── redis/
    │           ├── ftp/
    │           ├── static_website/
    │           ├── adminer/
    │           └── portainer/
    └── secrets/              # Created locally; ignored by Git
```

**Important:** The Makefile is in **`inception/`**, **not** at the Git repository root. All following `make` commands run from there.

## 🚀 Quick start

### Requirements

A Debian-based **virtual machine** (as required by the subject), Docker Engine, the Docker Compose V2 plugin, GNU Make, Git and permission to run Docker. Ensure the VM can download packages during image builds.

### 1 — Clone the repository

```bash
git clone https://github.com/haytham-hammioui/42_INCEPTION_1337.git
cd 42_INCEPTION_1337/inception
```

### 2 — Set up local configuration

Create `srcs/.env` with **non-secret** WordPress settings for your deployment:

```dotenv
WP_URL=https://hhammiou.42.fr
WP_TITLE=Inception
WP_ADMIN_USER=omerta
WP_ADMIN_EMAIL=omerta@example.com
WP_USER=haytham
WP_USER_EMAIL=haytham@example.com
```

Replace the login, site URL and example email addresses when adapting the project to your own 42 account. The admin username must **not** contain `admin`.

The current Compose file uses **four Docker Compose file-backed secrets**. Create these files locally and give each one a **different, nonempty password**:

```text
inception/secrets/db_password.txt
inception/secrets/wp_admin_password.txt
inception/secrets/wp_user_password.txt
inception/secrets/ftp_password.txt
```

**Never commit passwords, tokens, private keys or `.env` files.** For safe creation and the permissions required by the WordPress PHP-FPM worker, follow **[Developer Documentation — Secrets](inception/DEV_DOC.md#3-secrets)**. Note that the current MariaDB startup script restricts the characters accepted in the DB password; see that guide before choosing it.

Docker Compose mounts secret files inside the relevant containers under `/run/secrets/`.

### 3 — Prepare storage and local domain

The current Compose file uses **`${HOME}/data/mariadb`** and **`${HOME}/data/wordpress`**. On the intended VM account (`hhammiou`), that resolves to `/home/hhammiou/data/...`.

```bash
mkdir -p "$HOME/data/mariadb" "$HOME/data/wordpress"
```

If browsing **inside the Debian VM**, resolve the local domain using a `/etc/hosts` entry:

```text
127.0.0.1 hhammiou.42.fr
```

For browser access **outside the VM**, use a reachable VM address or configure VirtualBox port forwarding instead. This domain is a **local evaluation domain**, not a deployed public website.

### 4 — Build and run

```bash
make config          # Validate the Compose configuration
make                 # Build and start the configured services
make status          # List containers
```

Then open `https://hhammiou.42.fr`. A self-signed development TLS certificate may trigger a browser warning.

Useful commands:

```bash
make logs            # Follow container logs (Ctrl+C to exit)
make stop            # Stop containers, keep data
make start           # Start stopped containers
make down            # Remove containers, preserve named volumes
```

⚠️ **Do not run `make fclean CONFIRM=YES` unless you deliberately want to delete persistent project data.**

For the full setup and troubleshooting reference, read **[USER_DOC.md](inception/USER_DOC.md)** and **[DEV_DOC.md](inception/DEV_DOC.md)**.

## 🧪 Prove the services work

A running container isn't enough for a defense. Show actual behavior:

| Service | Small real test |
|---|---|
| NGINX | Open the WordPress site on HTTPS and verify HTTP port 80 is not served by NGINX |
| WordPress | Publish a post, edit a page, submit a comment, upload an image |
| MariaDB | Log in and find the WordPress post/comment in `wp_posts` / `wp_comments` |
| Volumes | Show the uploaded image in `wp-content/uploads`, then verify persistence after a VM reboot |
| Redis | `docker exec redis redis-cli ping` and `docker exec wordpress wp redis status --allow-root` |
| FTP/FTPS | Upload a text file using encrypted `curl`, then read it from the WordPress container |
| Lighttpd | Open the portfolio, navigate and test its JavaScript |
| Adminer | Log in using `mariadb` as the server name and inspect the WordPress tables |
| Portainer | View eight containers, inspect logs and restart a noncritical service |

**[➡️ Open the step-by-step defense guide](docs/DEFENSE_GUIDE.md)** for commands that demonstrate real functionality, not only HTTP status codes. The guide also includes **[how to change NGINX, WordPress/PHP-FPM and MariaDB ports](docs/DEFENSE_GUIDE.md#10-changing-ports-for-the-three-mandatory-services)** for learning and defense questions.

## 📚 Learning journey

The **roadmap** is the learning plan, while **`docs/learn/`** contains the concepts, notes and exercises I studied while following it. These paths are relative to this root `README.md`; see the [documentation index](docs/README.md) for links relative to `docs/`. Both resources live under **`docs/`** in this documentation layout.

Want to **understand Inception before copying Dockerfiles**? Start here:

**[📘 Browse `docs/learn/`](docs/learn/)** — personal notes and learning resources.  
**[🗓️ Follow `docs/Roadmap.md`](docs/Roadmap.md)** — Linux processes, Docker fundamentals, networking, Compose, volumes, secrets, MariaDB, PHP-FPM, WordPress, NGINX/TLS and testing.  
**📄 Project subject** — use the official PDF supplied through the 42 platform for your evaluation.  
**[🛠️ Explore the implementation](inception/README.md)** — source structure, configuration and runtime documentation.

### Concepts to understand before the defense

| Concept | In one sentence |
|---|---|
| Image vs. container | An image is a template; a container is an instance of that image. |
| Docker vs. VM | Containers share the host kernel; VMs include a guest operating system and kernel. |
| Dockerfile vs. Compose | Dockerfile builds an image; Compose defines how multiple containers run together. |
| `localhost` vs. service name | `localhost` is the current network namespace; `mariadb` is resolved by Docker DNS inside the Compose network. |
| `EXPOSE` vs. `ports` | `EXPOSE` documents a container port; `ports` publishes it on the Docker host. |
| `exec` / PID 1 | `exec` replaces the startup shell with the real server process, improving lifecycle and signal handling. |
| Named volumes | Data can outlive container recreation; the project's mandatory volumes use host-backed directories. |
| Secrets | Runtime credentials are supplied through mounted secret files, not baked into images. |

## 🛡️ Security notes

- **Educational deployment only.** Don't expose Adminer, Portainer or unauthenticated Redis to an untrusted network.
- Portainer's Docker socket mount provides extensive control over the host; keep the interface protected.
- FTPS and HTTPS use locally generated certificates in this project; a self-signed certificate is not publicly trusted.
- Source code and examples can be shared, **never credentials or private keys**. Review the complete Git history before publication.
- Use the 42 subject and your evaluator's current rules as the source of truth for grading.

## 🤝 Contributing & questions

If you find a mistake, have a better explanation or want to suggest a useful exercise, open a [GitHub issue](https://github.com/haytham-hammioui/42_INCEPTION_1337/issues). The goal is to help other students learn **how and why** the infrastructure works, not simply copy it.

## 👨‍💻 Author

**Haytham Hammioui** · 1337 Coding School / 42 Network  
[GitHub](https://github.com/haytham-hammioui) · [LinkedIn](https://www.linkedin.com/in/haytham-hammioui09/)

### References

- [Docker documentation](https://docs.docker.com/) · [Docker Compose](https://docs.docker.com/compose/)
- [NGINX](https://nginx.org/en/docs/) · [PHP-FPM](https://www.php.net/manual/en/install.fpm.php)
- [MariaDB](https://mariadb.com/docs/) · [WordPress](https://wordpress.org/documentation/)
- [Redis](https://redis.io/docs/) · [vsftpd](https://security.appspot.com/vsftpd.html)

---

<div align="center">

**Built to learn. Documented to help others learn. 🐳**

</div>
