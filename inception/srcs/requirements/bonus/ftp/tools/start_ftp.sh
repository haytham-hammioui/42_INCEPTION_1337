
#!/bin/sh

set -eu  # Exit on errors and undefined variables.

FTP_USER="ftpuser"                              # Name of our FTP user.
FTP_PASSWORD_FILE="/run/secrets/ftp_password"   # Docker secret containing the FTP password.
WP_CONTENT="/srv/ftp/wordpress/wp-content"      # WordPress content directory.
UPLOADS_DIR="$WP_CONTENT/uploads"               # Directory where FTP can upload files.
SSL_DIR="/etc/vsftpd/ssl"                       # Directory for the TLS certificate and key.

echo "Starting FTP initialization..."

# ==========================================
# 1. CREATE THE FTP USER
# ==========================================

if ! id "$FTP_USER" >/dev/null 2>&1; then      # Check if the FTP user doesn't exist.
    useradd -m -s /usr/sbin/nologin "$FTP_USER" # Create the user without normal shell access.
fi

# ==========================================
# 2. CONFIGURE THE PASSWORD
# ==========================================

if [ ! -r "$FTP_PASSWORD_FILE" ]; then          # Check that the password secret is readable.
    echo "ERROR: FTP password secret missing!" >&2
    exit 1
fi

FTP_PASSWORD="$(cat "$FTP_PASSWORD_FILE")"     # Read the password from the Docker secret.

if [ -z "$FTP_PASSWORD" ]; then                 # Reject an empty password.
    echo "ERROR: FTP password is empty!" >&2
    exit 1
fi

printf '%s:%s\n' "$FTP_USER" "$FTP_PASSWORD" | chpasswd  # Set the FTP user's password.

unset FTP_PASSWORD                              # Remove the shell variable.

# ==========================================
# 3. ALLOW FTP AUTHENTICATION
# ==========================================

if ! grep -qxF /usr/sbin/nologin /etc/shells; then  # Check if nologin is accepted by PAM.
    echo "/usr/sbin/nologin" >> /etc/shells          # Allow FTP login without allowing shell access.
fi

# ==========================================
# 4. PREPARE THE WORDPRESS VOLUME
# ==========================================

mkdir -p "$UPLOADS_DIR"                        # Create the uploads folder if missing.

usermod -aG www-data "$FTP_USER"                # Add ftpuser to the WordPress group.

chgrp www-data "$UPLOADS_DIR"
chmod 2775 "$UPLOADS_DIR"
chmod go-w "$WP_CONTENT"

# ==========================================
# 5. GENERATE THE TLS CERTIFICATE
# ==========================================

mkdir -p "$SSL_DIR"

if [ ! -f "$SSL_DIR/vsftpd.crt" ] || [ ! -f "$SSL_DIR/vsftpd.key" ]; then
    echo "Generating FTP TLS certificate..."

    openssl req -x509 -nodes \
        -newkey rsa:2048 \
        -keyout "$SSL_DIR/vsftpd.key" \
        -out "$SSL_DIR/vsftpd.crt" \
        -days 365 \
        -subj "/CN=hhammiou.42.fr" \
        -addext "subjectAltName=DNS:hhammiou.42.fr"

    chmod 600 "$SSL_DIR/vsftpd.key"
    chmod 644 "$SSL_DIR/vsftpd.crt"
fi

# ==========================================
# 6. START FTP SERVER
# ==========================================

echo "FTP initialization completed."
echo "Starting vsftpd..."

exec /usr/sbin/vsftpd /etc/vsftpd.conf
