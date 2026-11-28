# Inception — Developer Documentation

## Architecture

The **three mandatory** service images are built from local Debian Bookworm Dockerfiles:

```text
Host/VM HTTPS :443
      |
      v
  nginx container
      | FastCGI :9000
      v
 wordpress container (PHP-FPM)
      | MySQL :3306
      v
  mariadb container
```

They communicate on a Docker Compose user-defined bridge network. Within the mandatory stack, only NGINX publishes a port to the host. WordPress and MariaDB expose internal container ports, not externally published host ports. Five optional bonuses add Redis, FTPS, Lighttpd, Adminer and Portainer; see the bonus section below.

Project configuration lives in `srcs/docker-compose.yml`, with service Dockerfiles and startup scripts under `srcs/requirements/`.

## Prerequisites

- Debian Linux virtual machine with a working Docker Engine and Docker Compose V2 plugin.
- GNU Make, a shell and permission to run Docker commands.
- Ability to modify `/etc/hosts` for the intended browser/VM networking arrangement.
- Project checked out at a writable path in the Debian VM.

Verify:

```bash
docker --version
docker compose version
make --version
```

## Configure from scratch

### 1. Project location and data directories

The current Compose configuration pins its volume source paths to:

```text
/home/hhammiou/data/mariadb
/home/hhammiou/data/wordpress
```

Create them:

```bash
mkdir -p /home/hhammiou/data/mariadb /home/hhammiou/data/wordpress
```

If deploying under a different login, adjust the Compose volume `driver_opts.device` paths, the expected domain and any other login-specific settings first. Ensure that the MariaDB process can initialize and write to the database directory and that WordPress/PHP-FPM can write to the WordPress directory.

### 2. Environment file

Create `srcs/.env`:

```dotenv
WP_URL=https://hhammiou.42.fr
WP_TITLE=Inception
WP_ADMIN_USER=omerta
WP_ADMIN_EMAIL=omerta@example.com
WP_USER=haytham
WP_USER_EMAIL=haytham@example.com
```

The administrator username must not contain `admin`. These variables are not passwords. The file is local and ignored by Git.

### 3. Secrets

Create the local secret directory and independent secret files (including the FTP password if that bonus is enabled). Do not use actual credentials in commands committed to source control.

```bash
mkdir -p secrets
chmod 700 secrets

# Enter each password interactively; the input is not echoed.
for name in db_password wp_admin_password wp_user_password ftp_password; do
    printf 'Enter %s: ' "$name" >&2
    IFS= read -r -s password || exit 1
    printf '\n' >&2
    test -n "$password" || { echo 'Empty password forbidden' >&2; exit 1; }
    printf '%s' "$password" > "secrets/${name}.txt"
    unset password
done

chmod 600 secrets/*.txt
```

**Shell portability note:** `read -s` is supported in Bash, not POSIX `sh`; run the above interactive snippet from Bash, or create the files securely using your preferred secret-management method.

The current MariaDB initialization script accepts the database password only if it contains letters, digits or characters from `_@%+=.,:-`. Choose a strong unique password satisfying that current script restriction.

**Important PHP-FPM permission requirement:** WordPress reads the MariaDB secret from `/run/secrets/db_password` at runtime as `www-data` (UID/GID 33). With the current file-backed Compose secret setup, ensure the source file is readable by GID 33 while remaining inaccessible to unrelated users:

```bash
sudo chgrp 33 secrets/db_password.txt
chmod 640 secrets/db_password.txt
```

The exact ownership/mode behavior depends on Docker's local file-backed secret mount implementation; verify readability in the running WordPress container. The administrator, subscriber and FTP password files can remain mode `600` if only startup tasks running as root require them. Never output secret contents as part of diagnostics.

### 4. Domain resolution

The local domain is `hhammiou.42.fr`. When testing with a browser inside the VM, add an appropriate `/etc/hosts` entry such as:

```text
127.0.0.1 hhammiou.42.fr
```

For browser access from another machine, configure routing/port forwarding and hostname resolution for that machine instead. A forwarded VM HTTPS host port different from 443 may require including that port in the browser URL unless an additional forwarding rule maps it to 443.

## Build and launch

From the repository root:

```bash
make config       # Prepare paths and validate Compose configuration
make build        # Build the service images
make              # Default target: build/start the project
make status       # Show services
```

The Makefile uses the equivalent of `docker compose -f srcs/docker-compose.yml`. Direct Compose commands must include `-f srcs/docker-compose.yml` when run from the repository root:

```bash
docker compose -f srcs/docker-compose.yml config
docker compose -f srcs/docker-compose.yml ps
docker compose -f srcs/docker-compose.yml logs --tail=100
```

Check HTTPS and database connectivity:

```bash
curl -kI https://hhammiou.42.fr

docker exec nginx nginx -t

docker exec wordpress wp db check --path=/var/www/html --allow-root
```

The NGINX container creates a self-signed TLS certificate at startup, so `curl -k` bypasses local certificate validation solely for development testing. TLS configuration allows TLS 1.2 and TLS 1.3.

## Container and process management

```bash
make start
make stop
make restart
make down
make up
make status
make logs

docker inspect nginx
docker top nginx
docker stats --no-stream
```

Entrypoint scripts, **where used**, execute the service daemon in the foreground (`exec`); services without scripts use foreground `CMD` processes so Docker can track the main process. Services use `restart: unless-stopped`. An intentional `docker stop`/`docker kill` is different from an unexpected process crash for restart-policy behavior.

## Networks and volumes

Inspect the Compose network and named volumes:

```bash
docker network ls
docker network inspect srcs_inception

docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data
```

These names assume the Compose project name resolves to `srcs`; check `docker network ls` and `docker volume ls` if your environment assigns different names.

The two **mandatory** Compose named volumes use the Docker `local` driver with `driver_opts` and a host directory:

```yaml
volumes:
  mariadb_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /home/hhammiou/data/mariadb

  wordpress_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /home/hhammiou/data/wordpress
```

MariaDB mounts the first volume at `/var/lib/mysql`. WordPress mounts the second at `/var/www/html`; NGINX mounts the WordPress volume read-only to serve static files. The FTP bonus also mounts the WordPress volume at `/srv/ftp/wordpress` for shared uploads. Portainer uses an additional named volume, `portainer_data`, for its own settings. Deleting or recreating a container does not delete this stored content.

### Persistence test (non-destructive)

1. Create a draft post or another identifiable record in WordPress.
2. Run `make down`, which removes the project containers but preserves named volumes.
3. Run `make` again.
4. Verify that the record and users are still present.
5. Inspect the host data folders and named-volume configuration if needed.

**Do not** use `make fclean CONFIRM=YES` for a persistence test; it intentionally destroys project volumes and data. Use it only when deliberately resetting a disposable environment, after ensuring backups exist.

## Security and troubleshooting

- Never put passwords into the Dockerfile, `.env` file, image build arguments, command-line flags or Git commits.
- `.gitignore` includes `secrets/` and `srcs/.env`; note that it does not remove previously committed files or secret values from Git history.
- Use `git status`, `git ls-files`, and a carefully reviewed history audit before publishing. Do not print or paste actual secret values.
- A `500` response during WordPress PHP execution can result from the PHP-FPM worker lacking permission to read `/run/secrets/db_password`.
- If a service is failing, inspect `docker compose -f srcs/docker-compose.yml logs --tail=100 SERVICE` and its restart status.
- The MariaDB entrypoint starts a temporary socket-only server for idempotent initialization and then `exec`s the real daemon.
- Replacing a password secret file after initialization does **not** automatically update the password already stored in MariaDB or WordPress. Rotate those credentials in the applications/databases as well.

## Source map

| Source | Responsibility |
|---|---|
| `Makefile` | Convenient Compose lifecycle commands and validation |
| `srcs/docker-compose.yml` | Services, builds, network, volumes, secrets and restart policies |
| `srcs/.env` | Non-sensitive WordPress configuration |
| `srcs/requirements/mariadb/Dockerfile` | MariaDB image build |
| `srcs/requirements/mariadb/tools/start_mariadb.sh` | Database initialization and daemon startup |
| `srcs/requirements/wordpress/Dockerfile` | WordPress/PHP-FPM image build |
| `srcs/requirements/wordpress/tools/start_wordpress.sh` | WordPress installation/users and PHP-FPM startup |
| `srcs/requirements/nginx/Dockerfile` | NGINX image build |
| `srcs/requirements/nginx/conf/nginx.conf` | HTTPS, TLS and FastCGI routing |
| `srcs/requirements/nginx/tools/start_nginx.sh` | Development certificate generation and NGINX startup |

## Bonus architecture and implementation

The current stack adds five custom-built bonus services to the three mandatory services. They share the Compose network (`inception`, commonly named `srcs_inception` by Docker). Only publish ports where the bonus requires browser or FTP access.

| Service | Image implementation | Network connection / storage | Host access in current development setup |
|---|---|---|---|
| `redis` | Debian + Redis server; config file, foreground process | WordPress connects to `redis:6379`; used as object cache | None |
| `ftp` | Debian + `vsftpd`, TLS and initialization script | Shares the WordPress named volume, exposing `wp-content` for file transfer | TCP 21 and passive 21100–21110 |
| `static_website` | Debian + Lighttpd, static HTML/CSS/JS | Independent static files baked into its image | HTTP 8080 |
| `adminer` | Debian + CLI PHP/MySQL driver + Adminer PHP interface | Connects to `mariadb:3306` on the bridge network | Loopback TCP 8081 → container 8080 |
| `portainer` | Debian + Portainer executable | Docker socket `/var/run/docker.sock`; persistent `/data` via `portainer_data` | Loopback HTTPS 9443 |

The actual base release for each bonus is defined by its own Dockerfile: the Portainer Dockerfile in the implemented setup uses `debian:13`, while the mandatory services use Bookworm. Avoid claiming all images share a single Debian version.

### Redis

The `redis.conf` binds to the Docker network, listens on port 6379, and runs in the foreground (`daemonize no`). The WordPress Redis Object Cache plugin uses Redis as a cache, not as the source of permanent WordPress records. Verify both server and plugin:

```bash
docker exec redis redis-cli ping
docker exec wordpress wp redis status --path=/var/www/html --allow-root
```

In the current configuration, Redis protected mode is disabled so the other container can connect without additional credentials. **Never publish Redis port 6379 to an untrusted host/network.** If `save` settings are enabled, ensure the configured data directory is writable; cache persistence is not required for the bonus.

### FTP over TLS

The FTP Dockerfile installs `vsftpd`, and its startup script creates the local FTP user, reads `/run/secrets/ftp_password`, prepares TLS material, and launches the FTP daemon. Explicit FTPS uses a TLS-secured control connection on port 21 and the passive data ports 21100–21110. `ftpuser` is granted controlled access to shared WordPress content.

```bash
docker logs ftp --tail 30
docker exec wordpress ls -l /var/www/html/wp-content/uploads/
```

Prove functionality with a real upload, not merely the fact that the container is running. Protect credentials and do not upload sensitive test files.

### Static site

The static portfolio lives under `srcs/requirements/bonus/static_website/website/` and is served by Lighttpd in the foreground (`lighttpd -D`). It does not require PHP-FPM or MariaDB. Its purpose is to demonstrate a separate static service using HTML, CSS and JavaScript.

```bash
curl -I http://127.0.0.1:8080
```

### Adminer

Adminer is a PHP database-management application. In the simplified implementation, its Dockerfile installs PHP CLI, the MySQL extension and Adminer, then uses `php -S 0.0.0.0:8080` as its foreground web process. Docker Compose maps loopback port 8081 to container port 8080. Adminer resolves `mariadb` through Docker DNS and uses the database account entered on its login screen; it does not need a separate database volume.

```bash
curl -I http://127.0.0.1:8081
```

PHP's built-in HTTP server is suitable for this local demonstration, not for an internet-facing production deployment.

### Portainer

Portainer runs in its own Debian-based container with a foreground binary process, serving HTTPS on 9443. Its `/data` named volume preserves Portainer users/settings, while the Docker socket enables local Engine administration.

```bash
curl -kI https://127.0.0.1:9443
docker inspect portainer --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'
```

After logging in, open the `local` environment → **Containers** and verify all eight running project services are visible. Mounting the Docker socket effectively grants control over the host's Docker Engine: use local-only access and an administrator password.

## Bonus checks and defense runbook

From the repository root, after a fresh VM build:

```bash
# Validate and list all configured services.
docker compose -f srcs/docker-compose.yml config --quiet
docker compose -f srcs/docker-compose.yml ps

# Mandatory HTTPS endpoint.
curl -kI https://hhammiou.42.fr

# Bonus web endpoints; HTTPS is required for Portainer.
curl -I http://127.0.0.1:8080
curl -I http://127.0.0.1:8081
curl -kI https://127.0.0.1:9443

# Cache and infrastructure visibility.
docker exec redis redis-cli ping
docker network ls
docker volume ls
docker stats --no-stream
```

**Functional demonstration:** log in to WordPress, create an identifiable test post, confirm it in the site/database, and demonstrate that it survives `make down` followed by `make` (do not remove volumes). Next, show a secure FTP upload, the standalone portfolio, WordPress's connected Redis cache, an Adminer login showing `wordpress` tables, and Portainer showing the running containers. HTTP responses alone do not prove database login or FTP uploads.

**VM reproducibility:** Docker is running on the development Ubuntu workstation in some tests; the final evaluation target remains the Debian VM. Check the VM username, host-backed paths (`/home/hhammiou/data/...`), `/etc/hosts`, HTTPS port forwarding, secrets, and bonus ports. Loopback-published Adminer/Portainer ports are available on the Docker host and need deliberate tunneling/forwarding for access from another machine.

### Submission audit

```bash
git status --short
git ls-files secrets srcs/.env
git diff --check
```

`git ls-files secrets srcs/.env` should return nothing. Verify all bonus Dockerfiles, configs, scripts and static website assets are tracked. Avoid committing local credentials, generated certificates or runtime data.

**Source map for bonuses:**

| Path | Purpose |
|---|---|
| `srcs/requirements/bonus/redis/` | Redis Dockerfile and `conf/redis.conf` |
| `srcs/requirements/bonus/ftp/` | FTPS Dockerfile, `conf/vsftpd.conf` and startup script |
| `srcs/requirements/bonus/static_website/` | Lighttpd Dockerfile/config and `website/` files |
| `srcs/requirements/bonus/adminer/Dockerfile` | Simplified PHP + Adminer service |
| `srcs/requirements/bonus/portainer/Dockerfile` | Portainer binary installation and startup |
