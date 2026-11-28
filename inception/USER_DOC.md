# Inception — User Documentation

## What the stack provides

This project runs a local WordPress website with **three mandatory containers** and **five optional bonus containers**:

| Service | Purpose | Access |
|---|---|---|
| NGINX | Accepts secure HTTPS connections and forwards PHP requests | Publicly exposed HTTPS port 443 |
| WordPress + PHP-FPM | Runs the WordPress website and admin dashboard | Internal Docker network only |
| MariaDB | Stores WordPress users, posts, settings and other database content | Internal Docker network only |
| Redis (bonus) | WordPress object cache | Internal `redis:6379` |
| FTP/FTPS (bonus) | Encrypted access to WordPress uploads and files | Port 21; passive TCP 21100–21110 |
| Static website (bonus) | Lighttpd-hosted HTML/CSS/JS portfolio | `http://localhost:8080` |
| Adminer (bonus) | MariaDB management from the browser | `http://127.0.0.1:8081` |
| Portainer (bonus) | Docker administration dashboard | `https://127.0.0.1:9443` |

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
secrets/ftp_password.txt                 # FTP bonus, when enabled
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

Expected in the full current setup: eight running service containers (`nginx`, `wordpress`, `mariadb`, `redis`, `ftp`, `static_website`, `adminer`, `portainer`) and an HTTP success response from WordPress once startup has completed.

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

## Use and verify the bonus services

All `localhost` URLs refer to the machine running Docker. If Docker is running inside a Debian VM and the browser is on your host laptop, configure the VM network/port forwarding first. Adminer and Portainer are bound to the Docker host loopback interface in the current Compose setup.

### Redis cache

```bash
docker exec redis redis-cli ping           # Expected: PONG
docker exec wordpress wp redis status --path=/var/www/html --allow-root
```

The Redis Object Cache WordPress plugin should report `Connected`. WordPress uses the Docker DNS name `redis` to reach it.

### FTP over TLS

Use an FTPS-capable client such as FileZilla: host is the Docker host or VM endpoint, port `21`, username `ftpuser`, password from the FTP secret file, and **explicit FTP over TLS**. If connecting across a VM NAT boundary, TCP ports `21` and `21100–21110` must be forwarded. Accept the self-signed development certificate only if it is the expected server.

Test a small upload into `uploads` and confirm it appears in WordPress's shared `wp-content/uploads` directory:

```bash
docker exec wordpress ls -l /var/www/html/wp-content/uploads/
```

Do not upload sensitive files during a public defense.

### Static portfolio

Visit `http://localhost:8080`, navigate through the projects and contact sections, and test the interactive elements.

```bash
curl -I http://127.0.0.1:8080
```

### Adminer

Visit `http://127.0.0.1:8081`, then use: system **MySQL**, server **`mariadb`**, database **`wordpress`**, and the configured MariaDB WordPress-user credentials. The username in the current setup is `wpuser`; never include its password in documentation. After login, inspect the database tables without revealing private data.

```bash
curl -I http://127.0.0.1:8081
```

A successful HTTP response proves the interface serves requests; logging in and viewing the WordPress tables proves the database connection works.

### Portainer

Visit `https://127.0.0.1:9443` and sign in with the Portainer admin account created during first use. The local environment should appear on the **Home** page; select it and choose **Containers** to view your eight services.

```bash
curl -kI https://127.0.0.1:9443
docker inspect portainer --format '{{range .Mounts}}{{println .Source "->" .Destination}}{{end}}'
```

Portainer's `/var/run/docker.sock` mount grants powerful access to the Docker host. Keep the UI local and protect its credentials. The development certificate may be self-signed.

## Quick evaluation checklist

1. Show `make`, `docker compose -f srcs/docker-compose.yml ps` and the Docker network.
2. Open WordPress through `https://hhammiou.42.fr` and log in to `/wp-admin/`.
3. Create a harmless test post, recreate containers **without removing volumes**, and verify the post persists.
4. Demonstrate `redis-cli ping`, a real FTPS file upload, the static portfolio, an Adminer database login, and Portainer's container list.
5. Show `docker volume ls`, `docker network ls`, and `docker logs nginx --tail 20`.
6. Check the entire demo again on the final Debian VM; passing tests on the workstation alone is insufficient.
