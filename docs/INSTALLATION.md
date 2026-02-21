# Odoo 19 Community Edition - Complete Installation Guide

This guide provides step-by-step instructions to install and configure Odoo 19 Community Edition on Ubuntu 24.04 LTS, replicating the production environment for North Refrigeration ERP.

## Table of Contents
1. [Prerequisites](#prerequisites)
2. [System Preparation](#system-preparation)
3. [PostgreSQL Installation](#postgresql-installation)
4. [Odoo 19 Installation](#odoo-19-installation)
5. [Nginx Reverse Proxy Setup](#nginx-reverse-proxy-setup)
6. [SSL/TLS Configuration](#ssltls-configuration)
7. [Custom Addons Deployment](#custom-addons-deployment)
8. [Service Management](#service-management)
9. [Security Hardening](#security-hardening)
10. [Backup Strategy](#backup-strategy)
11. [Troubleshooting](#troubleshooting)

---

## Prerequisites

### Server Requirements
- **Operating System:** Ubuntu 24.04 LTS (or Ubuntu 22.04 LTS)
- **CPU:** Minimum 2 vCPUs (Recommended: 4 vCPUs)
- **RAM:** Minimum 4GB (Recommended: 8GB for production)
- **Storage:** Minimum 40GB SSD (Recommended: 100GB+ for production with room for growth)
- **Network:** Public IPv4 address
- **Domain:** A registered domain name (e.g., `erp-yourcompany.com`)

### DNS Configuration
Before starting, ensure your domain's DNS A record points to your server's IP address:
```
A    erp-yourcompany.com    →    YOUR_SERVER_IP
A    www.erp-yourcompany.com →   YOUR_SERVER_IP
```

Allow 15-30 minutes for DNS propagation after making changes.

### Access Requirements
- Root or sudo access to the server
- SSH access configured

---

## System Preparation

### Step 1: Connect to Your Server
```bash
ssh root@YOUR_SERVER_IP
```

### Step 2: Update System Packages
```bash
apt update && apt upgrade -y
```

### Step 3: Set Timezone (Optional but Recommended)
```bash
timedatectl set-timezone America/New_York  # Adjust to your timezone
timedatectl
```

### Step 4: Set Hostname (Optional)
```bash
hostnamectl set-hostname erp-north-refrigeration
```

### Step 5: Install Essential Packages
```bash
apt install -y \
    wget \
    curl \
    git \
    build-essential \
    python3-dev \
    python3-pip \
    python3-venv \
    libxml2-dev \
    libxslt1-dev \
    libldap2-dev \
    libsasl2-dev \
    libtiff5-dev \
    libjpeg8-dev \
    libopenjp2-7-dev \
    zlib1g-dev \
    libfreetype6-dev \
    liblcms2-dev \
    libwebp-dev \
    libharfbuzz-dev \
    libfribidi-dev \
    libxcb1-dev \
    libpq-dev \
    fontconfig \
    xfonts-75dpi \
    xfonts-base \
    libssl-dev
```

---

## PostgreSQL Installation

Odoo requires PostgreSQL 13 or higher. We'll install PostgreSQL 16.

### Step 1: Install PostgreSQL
```bash
apt install -y postgresql postgresql-contrib
```

### Step 2: Verify PostgreSQL Installation
```bash
systemctl status postgresql
psql --version  # Should show: PostgreSQL 16.x
```

### Step 3: Create Odoo Database User
```bash
sudo -u postgres createuser --createdb --no-superuser --no-createrole odoo
```

### Step 4: Set Password for Odoo User
```bash
sudo -u postgres psql
```

In the PostgreSQL prompt:
```sql
ALTER USER odoo WITH PASSWORD 'odoo_db_pass';
\q
```

**Security Note:** Use a strong password in production! Replace `odoo_db_pass` with a secure password.

### Step 5: Configure PostgreSQL Authentication (Optional)
Edit `/etc/postgresql/16/main/pg_hba.conf`:
```bash
nano /etc/postgresql/16/main/pg_hba.conf
```

Ensure the following line exists for local connections:
```
local   all             odoo                                    md5
```

Restart PostgreSQL:
```bash
systemctl restart postgresql
```

### Step 6: Create Production Database
```bash
sudo -u postgres createdb -O odoo DARC
```

Replace `DARC` with your preferred database name.

---

## Odoo 19 Installation

### Step 1: Add Odoo Official Repository
```bash
wget -q -O - https://nightly.odoo.com/odoo.key | sudo gpg --dearmor -o /usr/share/keyrings/odoo-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/odoo-archive-keyring.gpg] http://nightly.odoo.com/19.0/nightly/deb/ ./" | sudo tee /etc/apt/sources.list.d/odoo.list
```

### Step 2: Update Package List
```bash
apt update
```

### Step 3: Install Odoo
```bash
apt install -y odoo
```

This will:
- Install Odoo 19 binaries
- Create `odoo` system user
- Install all standard Odoo modules
- Create systemd service file

### Step 4: Verify Installation
```bash
odoo --version
# Should output: Odoo Server 19.0-YYYYMMDD
```

### Step 5: Stop Odoo Service (We'll Configure Before Starting)
```bash
systemctl stop odoo
```

### Step 6: Configure Odoo
Edit `/etc/odoo/odoo.conf`:
```bash
nano /etc/odoo/odoo.conf
```

Replace with the following configuration:

```ini
[options]
; Odoo 19 Community Edition Configuration

; Master password for database management (CHANGE THIS!)
admin_passwd = CHANGE_THIS_MASTER_PASSWORD

; Database settings
db_host = False
db_port = False
db_user = odoo
db_password = odoo_db_pass
db_maxconn = 64

; Network
xmlrpc_port = 8069
longpolling_port = 8072
xmlrpc_interface =
proxy_mode = True

; Logging
logfile = /var/log/odoo/odoo-server.log
log_level = warn
log_handler = :WARNING

; Addons
addons_path = /usr/lib/python3/dist-packages/odoo/addons,/opt/odoo/custom-addons

; Workers (set to 0 for development, num_cpu*2+1 for production)
workers = 4
max_cron_threads = 2

; Memory Limits (adjust based on your server RAM)
limit_memory_hard = 2684354560
limit_memory_soft = 2147483648
limit_request = 8192
limit_time_cpu = 600
limit_time_real = 1200

; Misc
default_productivity_apps = True
without_demo = True
```

**Important Configuration Notes:**
- `admin_passwd`: Change this to a strong master password (used for database management)
- `db_password`: Must match the password you set for PostgreSQL user
- `workers`: Set to `0` for development/testing, or `CPU_cores * 2 + 1` for production
- `addons_path`: Includes custom addons path that we'll create later
- `proxy_mode = True`: Required when behind Nginx reverse proxy

### Step 7: Set Proper Permissions
```bash
chown root:odoo /etc/odoo/odoo.conf
chmod 640 /etc/odoo/odoo.conf
```

### Step 8: Create Custom Addons Directory
```bash
mkdir -p /opt/odoo/custom-addons
chown odoo:odoo /opt/odoo/custom-addons
chmod 755 /opt/odoo/custom-addons
```

### Step 9: Start Odoo Service
```bash
systemctl start odoo
systemctl enable odoo  # Enable auto-start on boot
```

### Step 10: Verify Odoo is Running
```bash
systemctl status odoo
curl http://localhost:8069
```

You should see HTML output from Odoo.

---

## Nginx Reverse Proxy Setup

Nginx will serve as a reverse proxy, providing SSL termination and improved performance.

### Step 1: Install Nginx
```bash
apt install -y nginx
```

### Step 2: Create Odoo Nginx Configuration
```bash
nano /etc/nginx/sites-available/odoo
```

Add the following configuration (replace `erp-yourcompany.com` with your domain):

```nginx
# Odoo 19 Nginx Configuration

upstream odoo {
    server 127.0.0.1:8069;
}

upstream odoo-longpolling {
    server 127.0.0.1:8072;
}

# HTTP server (will redirect to HTTPS after SSL is configured)
server {
    listen 80;
    server_name erp-yourcompany.com www.erp-yourcompany.com;

    # Security headers
    add_header X-Frame-Options SAMEORIGIN;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";

    # Proxy timeouts
    proxy_read_timeout 720s;
    proxy_connect_timeout 720s;
    proxy_send_timeout 720s;

    # Logging
    access_log /var/log/nginx/odoo.access.log;
    error_log  /var/log/nginx/odoo.error.log;

    # Increase max upload size for Odoo attachments
    client_max_body_size 200m;

    # Proxy headers
    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header Host $host;
    proxy_redirect off;

    # Longpolling (live chat, notifications, websockets)
    location /web/websocket {
        proxy_pass http://odoo-longpolling;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /longpolling {
        proxy_pass http://odoo-longpolling;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Real-IP $remote_addr;
    }

    # Main Odoo application
    location / {
        proxy_pass http://odoo;
        proxy_set_header Host $host;
    }

    # Cache static files
    location ~* /web/static/ {
        proxy_cache_valid 200 90m;
        proxy_buffering on;
        expires 864000;
        proxy_pass http://odoo;
    }

    # Gzip compression
    gzip on;
    gzip_min_length 1100;
    gzip_buffers 4 32k;
    gzip_types text/plain application/x-javascript text/xml text/css application/json;
    gzip_vary on;
}
```

### Step 3: Enable the Configuration
```bash
ln -s /etc/nginx/sites-available/odoo /etc/nginx/sites-enabled/odoo
```

### Step 4: Remove Default Nginx Site
```bash
rm /etc/nginx/sites-enabled/default
```

### Step 5: Test Nginx Configuration
```bash
nginx -t
```

Should output: `syntax is ok` and `test is successful`

### Step 6: Restart Nginx
```bash
systemctl restart nginx
systemctl enable nginx
```

### Step 7: Test Access
Visit `http://YOUR_DOMAIN` in your browser. You should see the Odoo database selection page.

---

## SSL/TLS Configuration

Secure your Odoo instance with free Let's Encrypt SSL certificates.

### Step 1: Install Certbot
```bash
apt install -y certbot python3-certbot-nginx
```

### Step 2: Obtain SSL Certificate
```bash
certbot --nginx -d erp-yourcompany.com -d www.erp-yourcompany.com
```

Follow the prompts:
- Enter your email address
- Agree to Terms of Service
- Choose whether to redirect HTTP to HTTPS (recommended: Yes)

### Step 3: Verify Certificate
```bash
certbot certificates
```

### Step 4: Test Auto-Renewal
```bash
certbot renew --dry-run
```

Certbot automatically creates a systemd timer for renewal. Verify:
```bash
systemctl list-timers | grep certbot
```

### Step 5: Test HTTPS Access
Visit `https://YOUR_DOMAIN` - you should see a secure connection.

---

## Custom Addons Deployment

### Step 1: Clone Custom Addons Repository
```bash
cd /opt/odoo
git clone https://github.com/forgecloudify/north-refrigeration-odoo-custom.git custom-addons-repo
```

### Step 2: Copy Addons to Custom Path
```bash
cp -r custom-addons-repo/addons/* custom-addons/
chown -R odoo:odoo custom-addons
```

### Step 3: Restart Odoo
```bash
systemctl restart odoo
```

### Step 4: Update Module List in Odoo
1. Access Odoo web interface: `https://YOUR_DOMAIN`
2. Login with admin credentials
3. Go to **Apps** menu
4. Click **Update Apps List** button
5. Search for your custom modules (e.g., "North Refrigeration Base")
6. Click **Install**

---

## Service Management

### Useful Commands

**Check Service Status:**
```bash
systemctl status odoo
systemctl status nginx
systemctl status postgresql
```

**Start/Stop/Restart:**
```bash
systemctl start odoo
systemctl stop odoo
systemctl restart odoo
```

**Enable/Disable Auto-Start:**
```bash
systemctl enable odoo   # Start on boot
systemctl disable odoo  # Don't start on boot
```

**View Logs:**
```bash
# Odoo logs
tail -f /var/log/odoo/odoo-server.log

# Nginx access logs
tail -f /var/log/nginx/odoo.access.log

# Nginx error logs
tail -f /var/log/nginx/odoo.error.log

# System journal (includes service start/stop)
journalctl -u odoo -f
```

---

## Security Hardening

### 1. Change Default Admin Password
After first login, immediately change the default admin password:
- Settings → Users & Companies → Users
- Click on "Administrator"
- Click "Change Password"

### 2. Secure Master Password
The `admin_passwd` in `/etc/odoo/odoo.conf` controls database operations. Use a strong password:
```bash
openssl rand -base64 32
```
Update in `/etc/odoo/odoo.conf` and restart Odoo.

### 3. Configure Firewall (UFW)
```bash
apt install -y ufw

# Allow SSH
ufw allow OpenSSH

# Allow HTTP and HTTPS
ufw allow 80/tcp
ufw allow 443/tcp

# Enable firewall
ufw enable

# Check status
ufw status
```

**Note:** Do NOT allow direct access to port 8069 or 8072. Nginx handles all external traffic.

### 4. Fail2Ban (Protect Against Brute Force)
```bash
apt install -y fail2ban

# Create Odoo jail
nano /etc/fail2ban/jail.d/odoo.conf
```

Add:
```ini
[odoo]
enabled = true
port = http,https
logpath = /var/log/odoo/odoo-server.log
maxretry = 5
bantime = 600
```

Restart Fail2Ban:
```bash
systemctl restart fail2ban
```

### 5. Disable Password Authentication for SSH
Edit `/etc/ssh/sshd_config`:
```bash
PasswordAuthentication no
PubkeyAuthentication yes
```

Restart SSH:
```bash
systemctl restart sshd
```

**Warning:** Ensure you have SSH key access before disabling password auth!

---

## Backup Strategy

### Automated Daily Backups

Create backup script:
```bash
mkdir -p /var/backups/odoo
nano /usr/local/bin/odoo-backup.sh
```

Add:
```bash
#!/bin/bash
BACKUP_DIR="/var/backups/odoo"
DB_NAME="DARC"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

su - postgres -c "pg_dump $DB_NAME" > "$BACKUP_DIR/${DB_NAME}_${TIMESTAMP}.sql"

# Keep only last 7 days
find $BACKUP_DIR -name "*.sql" -mtime +7 -delete
```

Make executable:
```bash
chmod +x /usr/local/bin/odoo-backup.sh
```

### Schedule Daily Backups
```bash
crontab -e
```

Add:
```
0 2 * * * /usr/local/bin/odoo-backup.sh
```

Runs daily at 2:00 AM.

### Manual Backup
```bash
su - postgres -c "pg_dump DARC" > /tmp/odoo_backup_$(date +%Y%m%d).sql
```

### Restore from Backup
```bash
systemctl stop odoo
su - postgres -c "psql DARC" < /path/to/backup.sql
systemctl start odoo
```

---

## Troubleshooting

### Odoo Service Won't Start
```bash
# Check logs
journalctl -u odoo -n 50

# Check configuration
odoo -c /etc/odoo/odoo.conf --test-enable
```

### Database Connection Issues
```bash
# Test PostgreSQL connection
su - postgres -c "psql DARC"

# Check PostgreSQL is running
systemctl status postgresql

# Verify user exists
su - postgres -c "psql -c '\du'"
```

### Nginx 502 Bad Gateway
```bash
# Check if Odoo is running
systemctl status odoo
curl http://localhost:8069

# Check Nginx error log
tail -f /var/log/nginx/odoo.error.log
```

### Module Installation Fails
```bash
# Check file permissions
ls -la /opt/odoo/custom-addons

# Ensure odoo user owns files
chown -R odoo:odoo /opt/odoo/custom-addons

# Check module dependencies in __manifest__.py
```

### High Memory Usage
Edit `/etc/odoo/odoo.conf`:
```ini
# Reduce workers
workers = 2

# Reduce memory limits
limit_memory_hard = 1342177280  # 1.25 GB
limit_memory_soft = 1073741824  # 1 GB
```

Restart Odoo:
```bash
systemctl restart odoo
```

---

## Next Steps

1. **Access Odoo:** `https://YOUR_DOMAIN`
2. **Create database** through web interface (if not created via command line)
3. **Install required apps** (Sales, Inventory, Accounting, etc.)
4. **Deploy custom modules** from your repository
5. **Configure CI/CD** for automated deployments (see [DEPLOYMENT.md](DEPLOYMENT.md))

---

## Additional Resources

- [Official Odoo Documentation](https://www.odoo.com/documentation/19.0/)
- [Odoo Community Forum](https://www.odoo.com/forum)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/16/)
- [Nginx Documentation](https://nginx.org/en/docs/)

---

## Support

For issues specific to North Refrigeration ERP, contact your system administrator or open an issue in the repository.
