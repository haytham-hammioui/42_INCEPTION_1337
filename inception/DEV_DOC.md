# Inception — Developer Documentation

## Architecture

Three Debian Bookworm images are built from local Dockerfiles:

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

They communicate on a Docker Compose user-defined bridge network. Only NGINX publishes a port to the host. WordPress and MariaDB expose internal container ports, not externally published host ports.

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

Create the local secret directory and three independent secret files. Do not use actual credentials in commands committed to source control.

```bash
mkdir -p secrets
chmod 700 secrets

# Enter each password interactively; the input is not echoed.
for name in db_password wp_admin_password wp_user_password; do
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

The exact ownership/mode behavior depends on Docker's local file-backed secret mount implementation; verify readability in the running WordPress container. The administrator and subscriber password files can remain mode `600` if only startup tasks running as root require them. Never output secret contents as part of diagnostics.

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

Each entrypoint ends by executing the service daemon in the foreground (`exec`), enabling Docker to track the actual main process. Services use `restart: unless-stopped`. An intentional `docker stop`/`docker kill` is different from an unexpected process crash for restart-policy behavior.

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

The two Compose named volumes use the Docker `local` driver with `driver_opts` and a host directory:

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

MariaDB mounts the first volume at `/var/lib/mysql`. WordPress mounts the second at `/var/www/html`; NGINX mounts the WordPress volume read-only to serve static files. Deleting or recreating a container does not delete this stored content.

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
