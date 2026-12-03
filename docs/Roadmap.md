# Inception Learning Roadmap

[← Documentation hub](README.md) · [🏠 Repository home](../README.md) · [📘 Notes from this roadmap](learn/) · [🧪 Defense guide](DEFENSE_GUIDE.md)

> This roadmap lives in `docs/Roadmap.md`. The learning notes are in `docs/learn/`; the runnable Docker project is in `inception/` at the repository root. The directory tree at the end describes the current project layout, not an extra Docker build context.

---

# 📅 Day 0 — Linux Process & Service Fundamentals

**Goal:**
Understand what a daemon is before Docker.

Read:
man systemd
man ps
man kill

Learn:
Process
PID
Parent process
Daemon
Foreground vs Background
Signals
SIGTERM
SIGKILL

Mini-task:

Run

ps aux

Find nginx PID

Kill it

Restart it

Observe the behavior.

Defense Questions

What is PID 1?
Why does Docker stop when PID 1 exits?
Difference between SIGTERM and SIGKILL?

---

# 📅 Day 1 — What Is a Container, Really?
**Goal:** Understand what Docker actually does under the hood before writing a single Dockerfile.
- Read: [Docker — What is a Container?](https://www.docker.com/resources/what-container/)
- Read: [Docker Get Started — Overview](https://docs.docker.com/get-started/overview/)
- Understand: a container is just a regular Linux process, isolated using **namespaces** (its own view of processes, network, filesystem) and limited using **cgroups** (CPU/memory limits) — it is *not* a mini virtual machine.
- Key question to answer before Day 2: *"If a container is just a process, what happens to it when that one process exits?"*

**Mini-task:** Run `docker run -it debian bash`, look at `ps aux` inside vs outside the container, then exit and notice the container stops immediately.

---

# 📅 Day 2 — Writing Your First Dockerfile
**Goal:** Understand how an image is built, layer by layer.
- Read: [Dockerfile reference](https://docs.docker.com/engine/reference/builder/)
- Understand each instruction: `FROM`, `RUN`, `COPY`, `WORKDIR`, `EXPOSE`, `CMD`
Understand: "penultimate stable version" means a pinned tag, not alpine/debian bare and not latest — e.g. check the current stable release, then pin the one before it explicitly (FROM debian:12.x style, not FROM debian). Re-verify this version number right before your final build, since it changes over time.
- Understand: every instruction creates a new **layer**, and Docker caches layers — this is why instruction *order* matters (put things that change rarely, like `apt install`, before things that change often, like `COPY .`).

**Mini-task:** Write a Dockerfile that installs `nginx` on Debian and prints "hello" on start. Build it (`docker build -t test .`) and run it.
Also create a .dockerignore next to this Dockerfile and add anything that shouldn't be copied into the build context (.git, local secrets, node_modules, etc.) — the subject's example tree shows one per service.

---

# 📅 Day 2.5 — Docker Images, Layers & Container Lifecycle

**Goal:**
Understand what actually happens after docker build.

- read:
Docker Images
docker history
docker image inspect

- Understand:
• Image layers
• Build cache
• OverlayFS (high level)
• Difference between an Image and a Container

- Learn:
docker history
docker image inspect
docker create
docker start
docker stop
docker pause
docker rm

Key Question:
"Why can multiple containers share one image?"

Mini-task:

docker history nginx

docker image inspect nginx

Create a container without running it.

Start it.

Pause it.

Unpause it.

Remove it.

Defense Questions:

Image vs Container?

Why are images immutable?

What is a Docker layer?

Why does Docker cache layers?

---

# 📅 Day 3 — PID 1 and Why "tail -f" Is Forbidden
**Goal:** Understand why the subject bans `tail -f`, `sleep infinity`, `while true`, and bare shells as entrypoints.
- Read: [Docker and the PID 1 zombie-reaping problem](https://blog.phusion.nl/2015/01/20/docker-and-the-pid-1-zombie-reaping-problem/)
- Understand: the first process a container runs becomes **PID 1**. Normally PID 1 (the OS init) is responsible for reaping dead child processes and forwarding signals like `SIGTERM`. A random shell script or `tail -f` doesn't do that job — so containers using these hacks don't shut down cleanly and can leak zombie processes.
- Understand: the fix is to make the **real service** (nginx, mysqld, php-fpm) be PID 1, usually via `exec` at the end of an entrypoint script — `exec` replaces the shell process instead of spawning a child, so the real daemon *becomes* PID 1.

**Mini-task:** Build a container with `CMD ["tail", "-f", "/dev/null"]`, run `docker kill -s TERM <container>`, and time how long it takes to actually stop. Compare with a container whose CMD is a real service.

---

# 📅 Day 4 — Docker Networking
**Goal:** Understand how containers talk to each other, and why `network: host` / `links:` are forbidden.
- Read: [Docker networking overview](https://docs.docker.com/network/)
- Read: [Bridge network driver](https://docs.docker.com/network/drivers/bridge/)
- Learn:

Docker DNS

Bridge network

Host network

Overlay network (overview)

Why bridge is used in Inception.
- Understand: a **user-defined bridge network** gives you automatic DNS — containers can reach each other by **service name** instead of IP. This is exactly how `nginx` will find `wordpress:9000` later.
- Understand: `network: host` removes network isolation entirely (defeats the purpose of Docker networking), and `links:`/`--link` is a legacy feature replaced by user-defined networks — that's why the subject bans both.

**Mini-task:** Create two containers on the same custom network (`docker network create mynet`) and `ping` one from the other by container name.

---

# 📅 Day 5 — Docker Compose Basics
Inception-specific Compose rules

Understand:

services
build
container_name
networks
volumes
environment
env_file
secrets
restart
depends_on

Then run:

docker compose config

and learn how to detect configuration mistakes before starting the stack.

Your roadmap already introduces depends_on vs service readiness, which is good.

**Goal:** Learn to orchestrate multiple containers as one stack.
- Read: [Compose file reference](https://docs.docker.com/reference/compose-file/)
- Read: [Compose — Getting started](https://docs.docker.com/compose/gettingstarted/)
- Learn:

healthcheck


restart:
  no
  always
  unless-stopped
  on-failure

- Difference between:

depends_on

and

service readiness.
- Understand: `services:`, `build:`, `environment:` / `env_file:`, `depends_on:`, `restart:` policies (`on-failure`, `always`).
- Key question: *"What's the difference between `depends_on` and actually waiting for a service to be ready?"* (spoiler: `depends_on` only waits for the container to *start*, not for MariaDB to actually accept connections — you'll need to handle that yourself in Day 9).

- Understand: Each service's image: name in docker-compose.yml matches its service name exactly (the subject requires "each Docker image must have the same name as its corresponding service") — check this with docker compose config and docker images.

**Mini-task:** Write a `docker-compose.yml` with two dummy services (e.g. two `alpine sleep`-based test containers — just for practice, not your real project) on a shared network, and bring them up with `docker compose up`.

---

# 📅 Day 5.5 — Debugging Docker Containers

- Goal:
Learn how to debug containers when something goes wrong.

- Read:
Docker CLI Reference

- Learn:

docker ps

docker logs

docker exec

docker inspect

docker stats

docker top

docker network inspect

docker volume inspect

Mini-task:

Run a container.

Inspect it.

View logs.

Enter it using docker exec.

Find its IP.

Inspect its mounted volumes.

Defense Questions:

How do you debug a crashing container?

Difference between docker exec and docker run?

How do you inspect a Docker network?

How do you inspect a volume?

---

# 📅 Day 6 — Volumes & Persistent Data
Goal: Understand Docker named volumes, persistence, and the exact Inception volume requirement.

Learn:

Named volume vs bind mount
Volume lifecycle
How containers mount volumes
Why WordPress files need persistence
Why MariaDB data needs persistence
How Docker manages named volumes
How the Inception requirement /home/<login>/data interacts with named volumes
Ownership/permissions: the UID that MariaDB/WordPress run as inside the container must actually be able to write to /home/<login>/data/... on the host. Check this explicitly — a root-owned or wrong-permission host directory is a common silent failure (container starts, but can't write, and you won't always get an obvious error).

Mini-task:

docker volume create test_volume
docker volume inspect test_volume


Run a container using it:

docker run --rm -v test_volume:/data alpine sh

Create a file inside /data, destroy the container, create another container using the same volume, and verify that the file remains.
After creating test_volume, deliberately chown the host-side directory to a different, non-matching UID and confirm the container fails or misbehaves — so you recognize this failure mode later on the real stack.


IMPORTANT: Before implementing the final Inception volumes, verify the exact evaluator interpretation of the subject's "named volumes" + /home/<login>/data requirement. Do not assume a bind-backed volume is automatically acceptable because the subject explicitly says bind mounts are not allowed.
---

# 📅 Day 7 — Secrets & Environment Variables
**Goal:** Learn to keep passwords out of your Dockerfiles and git history (a hard-fail zone in the subject).
- Read: [Compose — Using secrets](https://docs.docker.com/compose/how-tos/use-secrets/)
- Read: [The Twelve-Factor App — Config](https://12factor.net/config)
- Understand: `.env` is fine for **non-sensitive** config (domain name, DB names). Real passwords go through **Docker secrets**, mounted read-only at `/run/secrets/<name>` inside the container — your entrypoint script reads them with `$(cat /run/secrets/db_password)`.
Understand: ENV and ARG values in a Dockerfile get baked into the image's layer history — visible forever via docker history <image>, even if you never print them. This means secrets must never pass through ENV/ARG at build time, only get read at runtime from /run/secrets/<name> (mounted via the secrets: block). .env is for non-secret config only (domain name, DB name, usernames) — not passwords, even "temporarily."

**Mini-task:** Add a `secrets:` block to a test compose file, mount a fake password file, and write a one-line entrypoint script that prints its content (then imagine using that value instead of printing it).
Build a throwaway image using ARG DB_PASSWORD=test123, then run docker history <image> and confirm the value is visible in a layer — this is why ARG/ENV for secrets is banned.
Check that no credentials are accidentally committed:

git status
git grep -n -i "password"
git grep -n -i "secret"
git log -p

Then verify:

passwords are not in Dockerfiles
passwords are not in Git history
.env is handled correctly
secrets are mounted where needed
.gitignore protects local credentials

This is important because the subject explicitly says credentials/passwords in the Git repository can result in failure.

---

# 📅 Day 8 — MariaDB Fundamentals
**Goal:** Understand database initialization, users, and privileges before automating it.
- Read: [MariaDB — Getting Started](https://mariadb.com/kb/en/getting-started-with-mariadb/)
- Read: [MariaDB — CREATE USER](https://mariadb.com/kb/en/create-user/) and [GRANT](https://mariadb.com/kb/en/grant/)
- Understand: `mysqld` needs a data directory to be initialized once (`mysql_install_db` or similar) before it can start normally — running init twice will break things, so this must be **idempotent**.
- Key question: *"Why does the subject want two DB users, and why should the app connect with the non-root one?"*

**Mini-task:** Run a plain MariaDB container manually, connect with the `mysql` client, and manually create a database + two users (admin-style + regular) with `GRANT`.

- Learn:

InnoDB

vs

MyISAM

Why WordPress uses InnoDB.

---

# 📅 Day 9 — Automating MariaDB with an Entrypoint Script
**Goal:** Turn Day 8's manual steps into a script that runs safely every time the container starts.
- Read: [Bash scripting basics — conditionals & `[ -d ]` file tests](https://tldp.org/LDP/Bash-Beginners-Guide/html/sect_07_01.html)
- Pattern to implement:
```bash
#!/bin/sh
if [ ! -d "/var/lib/mysql/mysql" ]; then
  # first run: init DB, create databases/users from secrets
  ...
fi
exec mysqld_safe   # or exec mysqld, so it becomes PID 1
```
- Understand: check "has this already been initialized?" **before** doing setup, so restarts don't wipe/recreate data.

**Mini-task:** Write this entrypoint for your real `mariadb` service. Start it twice in a row and confirm the second start doesn't reset your data.
Failure simulation

Test:

First start
    ↓
MariaDB initializes
    ↓
Create database/users
    ↓
Stop container
    ↓
Start again
    ↓
NO reinitialization
    ↓
Existing data remains

Then:

create a test database/table
restart MariaDB
verify it still exists
recreate the container
verify it still exists

This gives you something concrete to explain during defense.
---

# 📅 Day 10 — PHP-FPM & the FastCGI Protocol
- concept: 
            Browser

              ↓

            NGINX

              ↓

            FastCGI

              ↓

            PHP-FPM

              ↓

            WordPress

              ↓

            MariaDB
**Goal:** Understand how nginx will talk to WordPress without WordPress needing its own web server.
- Read: [PHP — Installing/configuring PHP-FPM](https://www.php.net/manual/en/install.fpm.php)
- Read: [nginx — FastCGI module](https://nginx.org/en/docs/http/ngx_http_fastcgi_module.html)
- Understand: PHP-FPM is a **process manager** that listens on a port (commonly 9000) and executes PHP scripts when asked. nginx doesn't run PHP itself — it forwards `.php` requests to PHP-FPM via the FastCGI protocol and returns the result.
- Key point: PHP-FPM must listen on `0.0.0.0:9000` (not `127.0.0.1`), otherwise the nginx *container* can't reach it over the docker network.

**Mini-task:** Install php-fpm alone in a test container, check with `netstat`/`ss` that it's listening on 9000.
after PHP-FPM is running:

ss -lntp

Verify:

0.0.0.0:9000

Then understand:

Browser
   ↓
NGINX :443
   ↓
FastCGI
   ↓
PHP-FPM :9000
   ↓
WordPress
   ↓
MariaDB

You already have this architecture in the roadmap.

Add a defense question:

Why can't NGINX simply execute PHP itself?

---

# 📅 Day 11 — WordPress + WP-CLI
**Goal:** Learn to install and configure WordPress **without clicking through a browser wizard** — everything must be automated for the subject.
- Read: [WP-CLI](https://wp-cli.org/) — especially `wp core download`, `wp core install`, `wp user create`
- Read: [Editing wp-config.php](https://wordpress.org/documentation/article/editing-wp-config-php/)
- Understand: `wp-config.php` holds the DB connection info — this must be generated from env vars/secrets at container start, never hardcoded.
- Key question: *"How do you create the admin user with WP-CLI while respecting the 'no admin/administrator in the username' rule?"*

**Mini-task:** Point a test WP-CLI install at your Day 9 MariaDB container and run `wp core install` non-interactively from the command line.

---

# 📅 Day 12 — TLS / SSL & NGINX
**Goal:** Serve HTTPS with only TLS 1.2/1.3, and understand what a self-signed certificate actually is.
- Read: [nginx — Configuring HTTPS servers](https://nginx.org/en/docs/http/configuring_https_servers.html)
- Read: [Mozilla SSL Configuration Generator](https://ssl-config.mozilla.org/) (pick "Intermediate" as a reference for cipher suites)
- Understand: a certificate is just a public key + identity info, signed by someone. **Self-signed** means you signed it yourself (fine for this project — browsers will just show a warning, that's expected). Generate one with:
```bash
openssl req -x509 -nodes -days 365 \
  -newkey rsa:2048 \
  -keyout /etc/nginx/ssl/wordpress.key \
  -out /etc/nginx/ssl/wordpress.crt \
  -subj "/CN=<login>.42.fr"
```
- Understand the nginx directives: `ssl_certificate`, `ssl_certificate_key`, `ssl_protocols TLSv1.2 TLSv1.3;`

**Mini-task:** Generate a cert, configure nginx to serve HTTPS on 443, then run `openssl s_client -connect localhost:443 -tls1_1` and confirm it **fails** to connect (proving old TLS is disabled).

- Explain every directive:

server

listen

server_name

root

location

index

fastcgi_pass

include

ssl_certificate

ssl_certificate_key

ssl_protocols

Verify forbidden TLS versions

Test:

openssl s_client -connect localhost:443 -tls1
openssl s_client -connect localhost:443 -tls1_1
openssl s_client -connect localhost:443 -tls1_2
openssl s_client -connect localhost:443 -tls1_3

Expected:

TLS 1.0  → FAIL
TLS 1.1  → FAIL
TLS 1.2  → SUCCESS
TLS 1.3  → SUCCESS

The subject specifically requires TLS 1.2 or 1.3 only.

---

# 📅 Day 13 — Full Stack Integration
**Goal:** Connect all three services through Compose, network, and volumes — for real this time.
- Reread your own Day 5–7 notes on Compose, networking, and volumes.
- Assemble: `mariadb` (Day 9) + `wordpress` (Day 11) + `nginx` (Day 12) in one `docker-compose.yml`, on one network, with the two named volumes correctly pinned to `/home/<login>/data`.
- Add `<login>.42.fr` to `/etc/hosts` on the host, pointing at your VM's IP.

**Mini-task:** `make` from a clean state, then open `https://<login>.42.fr` in a browser and confirm the WordPress site loads and `/wp-admin` login works.

docker compose config

Inception architecture audit

Verify:

                    HTTPS :443
                         │
                         ▼
                    ┌─────────┐
                    │  NGINX  │
                    └────┬────┘
                         │
                    FastCGI :9000
                         │
                         ▼
                  ┌─────────────┐
                  │  WordPress  │
                  │  + PHP-FPM  │
                  └──────┬──────┘
                         │
                      MySQL
                         │
                         ▼
                    ┌─────────┐
                    │ MariaDB │
                    └─────────┘

Then verify:

NGINX is the only public entry point
only port 443 is exposed externally
WordPress has no NGINX
MariaDB has no NGINX
each service has its own container
all containers use the same Docker network

Those requirements come directly from the mandatory section.

---

# 📅 Day 13.5 — Full Infrastructure Testing

**Goal:**
Verify every requirement before hardening.

- Checklist:

✓ HTTPS works

✓ TLS1.2/1.3 only

✓ MariaDB persists

✓ WordPress persists

✓ Containers communicate

✓ Volumes persist

✓ Secrets loaded

✓ docker stats

✓ docker top

✓ No passwords in repository

✓ Restart policies work

✓ Domain resolves

✓ Browser loads correctly

 .dockerignore present per service
 Image name matches service name
 No ARG/ENV used for secrets — docker history clean
 Host volume directories have correct ownership/permissions

Mini-task:

Destroy every container.

Run make.

Everything should work automatically.

- Run:

docker inspect

docker logs

docker network inspect

docker volume inspect

openssl s_client

curl -k https://<login>.42.fr

- Defense Questions:

How do you know your infrastructure is healthy?

How do you verify persistence?

How do you verify TLS?

📋 Inception Subject Compliance Audit
Docker
 VM is used
 Docker Compose is used
 Custom Dockerfile for each service
 Alpine/Debian base image
 No ready-made service images
 No latest tag
 No network: host
 No links
 No infinite loop
 No tail -f
 No sleep infinity
Services
 NGINX dedicated container
 WordPress + PHP-FPM dedicated container
 MariaDB dedicated container
 NGINX only entry point
 Only HTTPS/443 externally
Security
 TLS 1.2/1.3 only
 No passwords in Dockerfiles
 .env exists
 Secrets properly handled
 No credentials in Git
 WordPress admin username doesn't contain admin
Persistence
 WordPress database persists
 WordPress files persist
 Correct named-volume implementation
 Data survives container deletion
Domain
 <login>.42.fr
 /etc/hosts configured
 Domain reaches VM
Containers
 Containers restart after crash
 PID 1 is the actual service
 No hacky keep-alive command

These requirements are all directly reflected in the subject.

---

# 📅 Day 14 — Hardening, Restart Policies & Testing
**Goal:** Make sure the whole stack survives crashes and a strict security audit.
- Read: [Compose — restart policies](https://docs.docker.com/reference/compose-file/services/#restart)
- Verify: every service has `restart: on-failure` (or `always`), and PID 1 is the real daemon on all three.
- Verify: no `network: host`, no `links:`, no `:latest` tag anywhere.
- Verify: `grep -ri password` across the whole repo **and** `git log -p` finds nothing.

**Mini-task:** `docker kill` each container one at a time and confirm it auto-restarts and data survives.

Full destruction test

docker compose down
docker system prune

Then rebuild from your repository:

make

Verify:

database still exists
WordPress files still exist
website works
login works
HTTPS works
services communicate
volumes persist

The goal is:

If I give my repository to another 42 student on a fresh VM, can they make the entire infrastructure work?

That's the standard you want.
---

# 📅 Day 15 — Documentation & Defense Prep
**Goal:** Be able to explain every line of your project out loud, and have the paperwork the subject requires.
- Write `README.md` (italic first line + Description + Instructions + Resources/AI-usage + the 4 required comparisons), `USER_DOC.md`, `DEV_DOC.md`.
- Reread the subject's Chapter IV (AI Instructions) — the evaluation includes a live "make a small change" step, which is specifically designed to catch people who copy-pasted AI output without understanding it.

**Mini-task:** Pick one random file in your project and explain it out loud, from memory, in under 2 minutes — no notes. If you can't, that's the part to restudy before your defense.

- final checklist:

□ No latest tag

□ No host network

□ No links

□ No passwords

□ Secrets working

□ Volumes persistent

□ HTTPS only

□ TLS1.2+

□ README

□ USER_DOC

□ DEV_DOC

□ Bonus works

---

# Day 16 — Full Inception Defense Simulation

Goal:
Be able to defend the entire project without relying on notes.

1. Architecture
   - Explain NGINX → PHP-FPM → WordPress → MariaDB
   - Explain Docker network
   - Explain volumes

2. Docker
   - Image vs container
   - Dockerfile
   - Layers
   - PID 1
   - ENTRYPOINT vs CMD
   - Why tail -f is forbidden

3. Networking
   - Docker DNS
   - Bridge network
   - Why network: host is forbidden
   - Why only NGINX exposes port 443

4. MariaDB
   - Initialization
   - Users
   - Privileges
   - Persistence
   - Idempotency

5. WordPress
   - WP-CLI
   - wp-config.php
   - PHP-FPM
   - FastCGI

6. NGINX
   - TLS
   - server_name
   - location
   - fastcgi_pass
   - certificates

7. Security
   - .env
   - secrets
   - Git history
   - passwords
   - admin username restriction

8. Break the project
   - Kill MariaDB
   - Kill WordPress
   - Kill NGINX
   - Restart everything
   - Verify persistence

9. Modification challenge
   - Change database name
   - Change domain
   - Change a configuration
   - Add/change a user
   - Rebuild without AI

10. Final question:
    "Explain your entire project from scratch in 10 minutes."

    ---

## 🎁 Then Bonus — NEW Day 17+

Only after Day 16 passes.

Your current bonus section is fine.

I would order it:

Day 17 — Redis
Day 18 — FTP
Day 19 — Static website
Day 20 — Adminer
Day 21 — Portainer (free-choice service)

But don't necessarily spend five full days if you can complete them faster.

Remember: the official subject says mandatory must be perfect before bonus is evaluated.

---

## 🔑 Project Structure — Where Files Actually Live

The **repository root** contains the learning materials. The Docker project and `Makefile` are inside `inception/`.

```text
42_INCEPTION_1337/
├── README.md                      # Project landing page
├── assets/
│   ├── architecture.svg
│   └── architecture.png
├── docs/
│   ├── README.md                 # Documentation index
│   ├── Roadmap.md                # This roadmap
│   ├── learn/                    # My notes and exercises
│   └── DEFENSE_GUIDE.md          # Evaluation tests and port changes
└── inception/                    # Runnable Docker project
    ├── Makefile
    ├── README.md
    ├── USER_DOC.md
    ├── DEV_DOC.md
    ├── secrets/                  # Local files; NEVER commit
    │   ├── db_password.txt
    │   ├── wp_admin_password.txt
    │   ├── wp_user_password.txt
    │   └── ftp_password.txt
    └── srcs/
        ├── .env                  # Local config; NEVER commit
        ├── docker-compose.yml
        └── requirements/
            ├── nginx/
            ├── wordpress/
            ├── mariadb/
            └── bonus/
                ├── redis/
                ├── ftp/
                ├── static_website/
                ├── adminer/
                └── portainer/
```

**Important:** After cloning the repository, use `cd 42_INCEPTION_1337/inception` before running `make`. The secret files, `.env`, and `/home/<login>/data/` directories are created locally and should not be committed to Git.

**Navigate:** [README](../README.md) · [Docs index](README.md) · [Learning notes](learn/) · [Implementation](../inception/)

## 📚 Essential References
- [Docker docs](https://docs.docker.com/)
- [Compose file reference](https://docs.docker.com/reference/compose-file/)
- [MariaDB Knowledge Base](https://mariadb.com/kb/en/)
- [WP-CLI](https://wp-cli.org/)
- [nginx docs](https://nginx.org/en/docs/)
- `man openssl`, `man 5 php-fpm.conf`