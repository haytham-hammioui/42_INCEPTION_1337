# 🧪 Inception — Real Functional Tests for a 42 Defense

[← Back to repository README](../README.md) · [📚 Learning notes](learn/) · [🗺️ Learning roadmap](Roadmap.md) · [Original developer documentation](../inception/DEV_DOC.md)

All commands below assume you've entered **`42_INCEPTION_1337/inception/`** on the Docker host (your Debian VM) and finished local setup. Run them only on your own test environment. Password prompts must stay private.

## 1. Architecture and mandatory requirements

```bash
make status
docker port nginx                 # Only HTTPS port 443 for NGINX
docker network ls
docker volume ls
```

Open **`https://hhammiou.42.fr`** in the VM browser, show the fully installed WordPress homepage, and verify **HTTP port 80 is unavailable** using:

```bash
curl --max-time 3 -v http://hhammiou.42.fr
```

Don't treat a browser's automatic HTTPS upgrade as proof that HTTP is closed.

Test TLS negotiation:

```bash
openssl s_client -brief -connect localhost:443 -tls1_2 </dev/null
openssl s_client -brief -connect localhost:443 -tls1_3 </dev/null
```

You should see **TLSv1.2** and **TLSv1.3**; ensure older versions are rejected. The self-signed certificate may be untrusted, which is permitted by the local project requirements.

## 2. WordPress content → MariaDB

In WordPress, log in using the administrator account, **publish a short post**, edit a page and add a comment using the regular account. Approve the comment if moderation is enabled.

Inspect the database with the *password prompt*, not with a password in your shell command:

```bash
docker exec -it mariadb mariadb -u wpuser -p wordpress
```

Then run SQL inside MariaDB (adapt the `wp_` table prefix if needed):

```sql
SHOW TABLES;
SELECT post_title, post_modified FROM wp_posts ORDER BY post_modified DESC LIMIT 5;
SELECT comment_content FROM wp_comments ORDER BY comment_ID DESC LIMIT 3;
EXIT;
```

**Explanation:** page text and comments live in MariaDB, **not** as editable HTML files in the WordPress volume.

## 3. WordPress file volume → uploaded image

Upload `test.png` from **WordPress admin → Media → Add New**. Verify it appears inside the container and in the host-backed volume:

```bash
docker exec wordpress find /var/www/html/wp-content/uploads -name test.png
find "$HOME/data/wordpress/wp-content/uploads" -name test.png
```

The mandatory named volumes correspond to `"$HOME/data/wordpress"` and `"$HOME/data/mariadb"` in the current Compose file.

## 4. Redis really caches WordPress

```bash
docker exec redis redis-cli ping
docker exec wordpress wp redis status --allow-root
docker exec redis redis-cli DBSIZE
```

The Redis Object Cache integration should report **Connected**. The Redis database may have cached keys. Check `INFO stats` and refresh WordPress to observe cache activity if you want an additional demonstration.

## 5. FTP: actual upload and download without FileZilla

Create a harmless text file, upload it with explicit FTPS and check WordPress can see it:

```bash
echo 'Hello from Inception FTPS!' > /tmp/inception-proof.txt
curl --ssl-reqd -k -u ftpuser -T /tmp/inception-proof.txt   ftp://127.0.0.1:21/uploads/inception-proof.txt
docker exec wordpress cat /var/www/html/wp-content/uploads/inception-proof.txt
```

Curl prompts for the FTP password. The `-k` option accepts the project's self-signed demo certificate; `--ssl-reqd` requires encrypted FTP. Don't publish verbose output with authentication details.

Download and compare:

```bash
curl --ssl-reqd -k -u ftpuser -o /tmp/inception-copy.txt   ftp://127.0.0.1:21/uploads/inception-proof.txt
cmp /tmp/inception-proof.txt /tmp/inception-copy.txt && echo 'Same content!'
```

## 6. Lighttpd: actual static site

Open **`http://localhost:8080`** and demonstrate project filters, links and responsive layout. Show the content is inside the image:

```bash
docker exec static_website ls /var/www/html
```

The static site doesn't depend on PHP or MariaDB.

## 7. Adminer: actual SQL query

Open **`http://localhost:8081`** from the VM. Use **MySQL**, server **`mariadb`**, database **`wordpress`** and the configured database user/password. Run:

```sql
SELECT post_title FROM wp_posts LIMIT 5;
```

Do not expose password hashes or user private data. A successful HTTP response alone doesn't verify DB connectivity.

## 8. Portainer: actual Docker control

Open **`https://localhost:9443`**, select the local environment and show the **Containers** page. Restart **`static_website`** (not MariaDB during a public demo). Check its updated start time:

```bash
docker inspect static_website --format '{{.State.StartedAt}}'
```

Portainer accesses Docker through `/var/run/docker.sock`, which is highly privileged. Keep the dashboard protected and local.

## 9. Persistence test after VM reboot

Keep your published post and uploaded image, reboot the **Debian VM**, run `make up` inside `inception/`, and demonstrate the post and image still exist. The WordPress and MariaDB named volumes preserve data across container recreation and restarts.

⚠️ Never use `make fclean CONFIRM=YES` or `docker compose down -v` for a persistence demonstration; those are destructive.

## 10. Changing ports for the three mandatory services

This is an **optional learning/defense exercise**. The final 42 mandatory configuration must have **NGINX published on HTTPS port 443**, and all three services must still communicate correctly. **Restore the original port settings before the evaluation.** Work in `42_INCEPTION_1337/inception/` for every command below.

**Understand the ports first:**

| Service | Default port in this project | What it represents |
|---|---|---|
| NGINX | `443` | HTTPS port reachable from the Docker host |
| WordPress + PHP-FPM | `9000` | **Internal FastCGI port**, not the WordPress website's HTTP port |
| MariaDB | `3306` | Internal MySQL protocol port (not published to the host) |

`EXPOSE` in a Dockerfile does **not** change the port a process listens on. Compose `ports:` **publishes** a container port on the host; `expose:` only declares a container port. You never need to change a WordPress page or SQL database row to change the **PHP-FPM listening port**.

### A. NGINX — easiest change: host port `443` → `8443`

In `srcs/docker-compose.yml`, change **only** the NGINX `ports` mapping:

```yaml
# Before
ports:
  - "443:443"

# After (experiment)
ports:
  - "8443:443"
```

Apply and test:

```bash
docker compose -f srcs/docker-compose.yml up -d nginx
docker port nginx
curl -kI https://localhost:8443
```

**Explanation:** NGINX still listens on `443` **inside** its container. Docker maps the host's `8443` to container port `443`. Open `https://hhammiou.42.fr:8443` inside the VM if that name resolves locally; WordPress's configured canonical URL can redirect back to `443`, so use `curl` for a clear port test.

**If asked to change the internal NGINX listening port too:** change `listen 443 ssl;` to `listen 8443 ssl;` in `srcs/requirements/nginx/conf/nginx.conf`, set Compose mapping to `"8443:8443"`, and update `EXPOSE` if present. Then rebuild:

```bash
docker compose -f srcs/docker-compose.yml up -d --build nginx
```

**Restore for evaluation:** `listen 443 ssl;` (if changed), Compose `"443:443"`, and rebuild/recreate the NGINX service as needed. The rubric explicitly requires HTTPS on **443**.

### B. WordPress — change PHP-FPM's *internal* port `9000` → `9001`

PHP-FPM normally reads its pool configuration from `/etc/php/8.2/fpm/pool.d/www.conf` **inside the Debian WordPress image**. You do not need a `conf/` folder in your repository. First inspect the currently configured port:

```bash
docker exec wordpress grep '^listen =' /etc/php/8.2/fpm/pool.d/www.conf
```

In `srcs/requirements/wordpress/Dockerfile`, **after PHP-FPM is installed**, either update the existing command that sets the port, or add this line:

```dockerfile
RUN sed -i 's/^listen = .*/listen = 0.0.0.0:9001/' /etc/php/8.2/fpm/pool.d/www.conf
```

In `srcs/requirements/nginx/conf/nginx.conf`, change:

```nginx
# Before
fastcgi_pass wordpress:9000;
# After
fastcgi_pass wordpress:9001;
```

If your WordPress Dockerfile or Compose file has `EXPOSE 9000` / `expose: ["9000"]`, update that declaration too. Change any readiness scripts or health checks that explicitly use port `9000`.

```bash
docker compose -f srcs/docker-compose.yml up -d --build wordpress nginx
docker exec wordpress grep '^listen =' /etc/php/8.2/fpm/pool.d/www.conf
curl -kI https://hhammiou.42.fr
```

**Explanation:** NGINX still serves the website on HTTPS `443`; it just sends FastCGI requests to `wordpress:9001` instead of `wordpress:9000`. No MariaDB changes are needed.

**Restore:** PHP-FPM `listen = 0.0.0.0:9000`, NGINX `fastcgi_pass wordpress:9000;`, and any corresponding `EXPOSE`/`expose`/readiness settings, then rebuild both services.

### C. MariaDB — change its *internal* port `3306` → `3307`

MariaDB's internal port is configured in MariaDB itself, **not** by changing only `EXPOSE`. In `srcs/requirements/mariadb/Dockerfile`, after MariaDB is installed, you can add a small config file with one build instruction:

```dockerfile
RUN printf '[mysqld]\nport=3307\n' > /etc/mysql/mariadb.conf.d/99-inception-port.cnf
```

If the Dockerfile already configures `port`, modify that existing setting instead. Ensure the MariaDB server still listens on the Docker bridge interface (not only `127.0.0.1` inside the container).

WordPress must point at the changed port. In `srcs/requirements/wordpress/tools/start_wordpress.sh`, find the code that **generates `DB_HOST`** and any database readiness check. Change the database host from `mariadb` (or `mariadb:3306`) to `mariadb:3307`, and change readiness checks that explicitly use `3306`.

**Existing deployments:** `wp-config.php` is in the persistent WordPress volume and may already contain the old port. While the WordPress container is still running, update that constant with WP-CLI:

```bash
docker exec wordpress wp config set DB_HOST 'mariadb:3307' --path=/var/www/html --allow-root
```

If `start_wordpress.sh` rewrites the config on every start, make sure its generation code also uses `3307`. If `srcs/docker-compose.yml` has `expose: ["3306"]`, update it to `3307`; **do not publish MariaDB to the host**.

Rebuild and check the new server setting:

```bash
docker compose -f srcs/docker-compose.yml up -d --build mariadb wordpress
docker exec -it mariadb mariadb -u wpuser -p wordpress
```

Inside the MariaDB prompt:

```sql
SHOW VARIABLES LIKE 'port';
EXIT;
```

The value should be `3307`. Open WordPress in the browser to confirm the database connection works. **Adminer** also needs `mariadb:3307` in its *Server* field during the experiment.

**Restore:** MariaDB `port=3306` (remove or edit the `99-inception-port.cnf` build instruction), the generated/persisted WordPress `DB_HOST` (`mariadb` or `mariadb:3306`), and the readiness / `expose` settings. Rebuild/recreate the affected services. **Do not delete the MariaDB or WordPress volumes.**

> **Defense summary (FR):** « Pour changer le port d'un service, je modifie le port d'écoute dans sa configuration, puis je mets à jour les autres services qui lui parlent. Pour NGINX, je peux aussi modifier uniquement le port publié par Docker avec `ports:`. Les ports internes de WordPress/PHP-FPM et de MariaDB restent privés. »

---

## 11. Last-minute checks

```bash
make status
git status --short
git ls-files | grep -E '(^|/)(secrets/|\.env$)' || true
```

The last command should find **no committed secret files**. Also inspect Git history and Dockerfile configuration for embedded credentials. The mandatory rubric must pass before bonuses are evaluated.
