# Inception — User Documentation

## What the stack provides

This project runs a local WordPress website with three containers:

| Service | Purpose | Access |
|---|---|---|
| NGINX | Accepts secure HTTPS connections and forwards PHP requests | Publicly exposed HTTPS port 443 |
| WordPress + PHP-FPM | Runs the WordPress website and admin dashboard | Internal Docker network only |
| MariaDB | Stores WordPress users, posts, settings and other database content | Internal Docker network only |

The website uses the development domain **`hhammiou.42.fr`**. Your browser must resolve that domain to the machine or forwarded endpoint serving HTTPS. Because NGINX uses a locally generated self-signed certificate, a browser certificate warning is expected.

## Start and stop the project

Run commands from the project root inside the Debian VM:

```bash
make               # Validate configuration, build, start
make status        # View container status
make stop          # Stop containers but preserve their data
make start         # Restart stopped containers
make down          # Remove containers; preserve persistent data
make up            # Build and start containers
```

Use `make logs` to follow logs. Press **Ctrl+C** to exit log viewing without stopping the services. If a service name is supported by the current Makefile, `make logs SERVICE=nginx` focuses on that service.

**Destructive operation:** `make fclean CONFIRM=YES` removes persistent project data. Do not run it to perform an ordinary restart or troubleshoot a login issue.

## Open the website and administration panel

- Website: **https://hhammiou.42.fr**
- Administration: **https://hhammiou.42.fr/wp-admin/**

The configured administrator account is **`omerta`**; the additional subscriber account is **`haytham`**. These usernames are examples from the current local configuration and may differ on a fresh deployment. Passwords must be retrieved from the secure local credential store used by the administrator, not from this documentation.

If browsing **inside the VM**, you can map `127.0.0.1 hhammiou.42.fr` in the VM's `/etc/hosts`. If browsing from the workstation, make sure the domain resolves to a reachable address or correctly configured forwarded HTTPS port. Mapping the workstation domain to `127.0.0.1` is not sufficient unless HTTPS port 443 is forwarded on that workstation.

## Locate and manage credentials

Credential files are held locally under the project root:

```text
secrets/db_password.txt
secrets/wp_admin_password.txt
secrets/wp_user_password.txt
```

Docker Compose mounts these files inside the relevant containers under `/run/secrets/`. `srcs/.env` contains non-sensitive WordPress settings such as site URL, site title, usernames and emails. The `secrets/` directory and `srcs/.env` are excluded from Git.

Keep these files private. Do not paste credentials into chats, screenshots, logs, commits, or issue reports. **Replacing a secret file after the first deployment does not automatically change the corresponding password stored by WordPress or MariaDB.** Password rotation requires updating the underlying application/database credentials consistently, or deliberately reinitializing a disposable environment.

## Check that services are healthy

```bash
make status

docker ps

curl -kI https://hhammiou.42.fr

docker compose -f srcs/docker-compose.yml logs --tail=50
```

Expected: three running containers (`nginx`, `wordpress`, `mariadb`) and an HTTP success response from the website once startup has completed.

For deeper verification:

```bash
docker exec nginx nginx -t

docker exec wordpress wp db check --path=/var/www/html --allow-root

docker stats --no-stream
```

If the site is unavailable, inspect the relevant container logs, ensure the Docker engine is running, verify domain/port forwarding, and confirm the container is up. Do not delete the persistent data directories merely to fix a temporary connectivity problem.

## Where data is stored

- MariaDB database: `/home/hhammiou/data/mariadb` on the Debian VM.
- WordPress application files/uploads: `/home/hhammiou/data/wordpress` on the Debian VM.

These are host directories backing **Docker named volumes**. Normal `make stop`, `make down`, and container recreation should not erase them. Back up these directories and the database consistently before significant changes.
