#!/bin/bash
set -Eeuo pipefail

# ==================================================
# BazarBD Database EC2 Setup
# OS          : Ubuntu 24.04 LTS
# Database    : MySQL 8.4 LTS
# AWS CLI     : Version 2
# Region      : ap-south-1
# ==================================================

LOG_FILE="/var/log/bazarbd-database-setup.log"

MYSQL_CONFIG="/etc/mysql/mysql.conf.d/mysqld.cnf"
MYSQL_KEYRING="/usr/share/keyrings/mysql-apt-keyring.gpg"

AWS_REGION="ap-south-1"
SSM_PARAMETER="/bazarbd/prod/db_password"

APP_DB="todo_app"
APP_USER="todo_user"

REPO_URL="https://github.com/Bhabotos/aws-3tier-todo-app.git"
APP_SOURCE="/opt/bazarbd-source"
SCHEMA_FILE="$APP_SOURCE/database/schema.sql"

# --------------------------------------------------
# LOGGING AND ERROR HANDLING
# --------------------------------------------------

exec > >(tee -a "$LOG_FILE") 2>&1

trap 'echo "ERROR: Database setup failed at line $LINENO. Check $LOG_FILE"' ERR

echo "=========================================="
echo "       BazarBD Database Setup"
echo "=========================================="

# --------------------------------------------------
# STEP 1: ROOT PERMISSION CHECK
# --------------------------------------------------

echo "STEP 1: Checking root permission..."

if [[ "$EUID" -ne 0 ]]; then
    echo "ERROR: Run this script as root."
    exit 1
fi

# --------------------------------------------------
# STEP 2: VERIFY UBUNTU 24.04
# --------------------------------------------------

echo "STEP 2: Verifying operating system..."

source /etc/os-release

if [[ "$ID" != "ubuntu" || "$VERSION_CODENAME" != "noble" ]]; then
    echo "ERROR: Ubuntu 24.04 LTS is required."
    exit 1
fi

echo "Operating System: $PRETTY_NAME"

# --------------------------------------------------
# STEP 3: INSTALL REQUIRED SYSTEM PACKAGES
# --------------------------------------------------

echo "STEP 3: Updating packages and installing tools..."

apt-get update

DEBIAN_FRONTEND=noninteractive apt-get install -y \
    ca-certificates \
    curl \
    gnupg \
    dirmngr \
    git \
    unzip

# --------------------------------------------------
# STEP 4: INSTALL AWS CLI V2
# --------------------------------------------------

echo "STEP 4: Installing AWS CLI v2..."

curl -fsSL \
    "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" \
    -o /tmp/awscliv2.zip

unzip -q /tmp/awscliv2.zip -d /tmp

if command -v aws >/dev/null 2>&1; then
    /tmp/aws/install --update
else
    /tmp/aws/install
fi

export PATH="/usr/local/bin:$PATH"

aws --version

rm -rf /tmp/aws /tmp/awscliv2.zip

# --------------------------------------------------
# STEP 5: IMPORT MYSQL SIGNING KEY
# --------------------------------------------------

echo "STEP 5: Importing MySQL signing key..."

install -d -m 0755 /usr/share/keyrings

GNUPGHOME="$(mktemp -d)"
chmod 700 "$GNUPGHOME"

export GNUPGHOME

gpg --batch \
    --keyserver hkps://keyserver.ubuntu.com \
    --recv-keys A8D3785C

gpg --batch \
    --export A8D3785C > "$MYSQL_KEYRING"

chmod 0644 "$MYSQL_KEYRING"

rm -rf "$GNUPGHOME"
unset GNUPGHOME

if [[ ! -s "$MYSQL_KEYRING" ]]; then
    echo "ERROR: MySQL signing key import failed."
    exit 1
fi

echo "MySQL signing key imported."

# --------------------------------------------------
# STEP 6: CONFIGURE MYSQL 8.4 REPOSITORY
# --------------------------------------------------

echo "STEP 6: Configuring MySQL 8.4 repository..."

cat > /etc/apt/sources.list.d/mysql.list <<EOF
deb [signed-by=$MYSQL_KEYRING] https://repo.mysql.com/apt/ubuntu/ noble mysql-8.4-lts
EOF

apt-get update

# --------------------------------------------------
# STEP 7: INSTALL MYSQL SERVER
# --------------------------------------------------

echo "STEP 7: Installing MySQL Server 8.4..."

DEBIAN_FRONTEND=noninteractive \
    apt-get install -y mysql-server

# --------------------------------------------------
# STEP 8: START MYSQL SERVICE
# --------------------------------------------------

echo "STEP 8: Starting MySQL service..."

systemctl enable mysql
systemctl restart mysql

if ! systemctl is-active --quiet mysql; then
    echo "ERROR: MySQL service is not running."
    exit 1
fi

# --------------------------------------------------
# STEP 9: CONFIGURE MYSQL NETWORK ACCESS
# --------------------------------------------------

echo "STEP 9: Configuring MySQL network access..."

if [[ ! -f "$MYSQL_CONFIG" ]]; then
    echo "ERROR: MySQL configuration file not found."
    exit 1
fi

if grep -qE '^[[:space:]]*bind-address[[:space:]]*=' "$MYSQL_CONFIG"; then

    sed -i \
        's/^[[:space:]]*bind-address[[:space:]]*=.*/bind-address = 0.0.0.0/' \
        "$MYSQL_CONFIG"

else

    echo "bind-address = 0.0.0.0" >> "$MYSQL_CONFIG"

fi

systemctl restart mysql

systemctl is-active --quiet mysql

# --------------------------------------------------
# STEP 10: RETRIEVE DATABASE PASSWORD FROM SSM
# --------------------------------------------------

echo "STEP 10: Retrieving database password from SSM..."

DB_PASSWORD="$(
    aws ssm get-parameter \
        --name "$SSM_PARAMETER" \
        --with-decryption \
        --query 'Parameter.Value' \
        --output text \
        --region "$AWS_REGION"
)"

if [[ -z "$DB_PASSWORD" || "$DB_PASSWORD" == "None" ]]; then
    echo "ERROR: Database password retrieval failed."
    exit 1
fi

if [[ ! "$DB_PASSWORD" =~ ^[a-fA-F0-9]{64}$ ]]; then
    echo "ERROR: Password format is invalid."
    exit 1
fi

echo "Database password retrieved successfully."

# --------------------------------------------------
# STEP 11: DOWNLOAD APPLICATION SCHEMA
# --------------------------------------------------

echo "STEP 11: Downloading database schema..."

if [[ -d "$APP_SOURCE/.git" ]]; then

    git -C "$APP_SOURCE" pull --ff-only

else

    rm -rf "$APP_SOURCE"

    git clone --depth 1 \
        "$REPO_URL" \
        "$APP_SOURCE"

fi

if [[ ! -f "$SCHEMA_FILE" ]]; then
    echo "ERROR: schema.sql not found."
    exit 1
fi

# --------------------------------------------------
# STEP 12: IMPORT DATABASE SCHEMA
# --------------------------------------------------

echo "STEP 12: Importing database schema..."

mysql --protocol=socket -uroot < "$SCHEMA_FILE"

# --------------------------------------------------
# STEP 13: CREATE APPLICATION DATABASE USER
# --------------------------------------------------

echo "STEP 13: Creating application database user..."

mysql --protocol=socket -uroot <<SQL

CREATE USER IF NOT EXISTS '${APP_USER}'@'%'
IDENTIFIED BY '${DB_PASSWORD}';

ALTER USER '${APP_USER}'@'%'
IDENTIFIED BY '${DB_PASSWORD}';

GRANT SELECT, INSERT, UPDATE, DELETE
ON ${APP_DB}.*
TO '${APP_USER}'@'%';

FLUSH PRIVILEGES;

SQL

# --------------------------------------------------
# STEP 14: VERIFY DATABASE AND TABLES
# --------------------------------------------------

echo "STEP 14: Verifying database and tables..."

DB_EXISTS="$(
    mysql --protocol=socket -Nse "
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.SCHEMATA
        WHERE SCHEMA_NAME='${APP_DB}';
    "
)"

if [[ "$DB_EXISTS" != "1" ]]; then
    echo "ERROR: Database $APP_DB does not exist."
    exit 1
fi

TABLE_COUNT="$(
    mysql --protocol=socket -Nse "
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA='${APP_DB}';
    "
)"

if [[ "$TABLE_COUNT" -lt 1 ]]; then
    echo "ERROR: No tables found in $APP_DB."
    exit 1
fi

echo "Database: $APP_DB"
echo "Tables found: $TABLE_COUNT"

# --------------------------------------------------
# STEP 15: TEST APPLICATION USER TCP CONNECTION
# --------------------------------------------------

echo "STEP 15: Testing application database connection..."

mysql \
    --protocol=TCP \
    -h 127.0.0.1 \
    -P 3306 \
    -u "$APP_USER" \
    -p"$DB_PASSWORD" \
    -e "SELECT 1;" "$APP_DB"

echo "Application database connection successful."

unset DB_PASSWORD

# --------------------------------------------------
# STEP 16: VERIFY MYSQL VERSION
# --------------------------------------------------

echo "STEP 16: Verifying MySQL version..."

MYSQL_VERSION="$(
    mysql -Nse "SELECT SUBSTRING_INDEX(VERSION(), '.', 2);"
)"

echo "Installed MySQL version: $MYSQL_VERSION"

if [[ "$MYSQL_VERSION" != "8.4" ]]; then
    echo "ERROR: MySQL 8.4 is required."
    exit 1
fi

# --------------------------------------------------
# STEP 17: VERIFY MYSQL PORT
# --------------------------------------------------

echo "STEP 17: Checking MySQL port..."

if ! ss -lnt | grep -q ':3306'; then
    echo "ERROR: MySQL port 3306 is not listening."
    exit 1
fi

# --------------------------------------------------
# STEP 18: FINAL SERVICE CHECK
# --------------------------------------------------

echo "STEP 18: Final MySQL service verification..."

systemctl is-active --quiet mysql

echo ""
echo "=========================================="
echo " BazarBD DATABASE SETUP COMPLETED"
echo "=========================================="

echo "OS              : $PRETTY_NAME"
echo "AWS CLI         : $(aws --version)"
echo "MySQL Version   : $MYSQL_VERSION"
echo "Database        : $APP_DB"
echo "Database User   : $APP_USER"
echo "Database Tables : $TABLE_COUNT"
echo "Database Port   : 3306"
echo "MySQL Service   : Running"
echo "TCP Test        : Passed"
echo "Log File        : $LOG_FILE"

echo "=========================================="

