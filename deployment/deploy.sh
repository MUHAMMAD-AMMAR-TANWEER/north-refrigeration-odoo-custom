#!/bin/bash
#
# Odoo Custom Addons Deployment Script
# Description: Deploys custom Odoo modules to production
# Usage: ./deploy.sh [--skip-backup] [--module MODULE_NAME]
#

set -e  # Exit on error

# Configuration
CUSTOM_ADDONS_PATH="/opt/odoo/custom-addons"
ODOO_SERVICE="odoo.service"
ODOO_USER="odoo"
BACKUP_DIR="/var/backups/odoo"
LOG_FILE="/var/log/odoo/deployment.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

# Parse arguments
SKIP_BACKUP=false
UPGRADE_MODULE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --skip-backup)
            SKIP_BACKUP=true
            shift
            ;;
        --module)
            UPGRADE_MODULE="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--skip-backup] [--module MODULE_NAME]"
            exit 1
            ;;
    esac
done

log "============================================"
log "Starting Odoo Custom Addons Deployment"
log "============================================"

# Pre-deployment checks
log "Running pre-deployment checks..."

# Check if running as root or with sudo
if [ "$EUID" -ne 0 ]; then
    error "This script must be run as root or with sudo"
fi

# Check if Odoo service exists
if ! systemctl list-unit-files | grep -q "$ODOO_SERVICE"; then
    error "Odoo service not found: $ODOO_SERVICE"
fi

# Check if Odoo is running
if ! systemctl is-active --quiet "$ODOO_SERVICE"; then
    error "Odoo service is not running"
fi

log "✓ Pre-deployment checks passed"

# Create backup (unless skipped)
if [ "$SKIP_BACKUP" = false ]; then
    log "Creating database backup..."
    bash /opt/odoo/deployment/backup.sh || error "Backup failed"
else
    warn "Skipping database backup (--skip-backup flag set)"
fi

# Ensure custom addons directory exists
if [ ! -d "$CUSTOM_ADDONS_PATH" ]; then
    log "Creating custom addons directory: $CUSTOM_ADDONS_PATH"
    mkdir -p "$CUSTOM_ADDONS_PATH"
    chown $ODOO_USER:$ODOO_USER "$CUSTOM_ADDONS_PATH"
    chmod 755 "$CUSTOM_ADDONS_PATH"
fi

# Set correct permissions
log "Setting file permissions..."
chown -R $ODOO_USER:$ODOO_USER "$CUSTOM_ADDONS_PATH"
find "$CUSTOM_ADDONS_PATH" -type d -exec chmod 755 {} \;
find "$CUSTOM_ADDONS_PATH" -type f -exec chmod 644 {} \;
log "✓ Permissions set"

# Restart Odoo service
log "Restarting Odoo service..."
systemctl restart "$ODOO_SERVICE"

# Wait for service to start
log "Waiting for Odoo to start (15 seconds)..."
sleep 15

# Check if service started successfully
if ! systemctl is-active --quiet "$ODOO_SERVICE"; then
    error "Odoo service failed to start after deployment"
fi

log "✓ Odoo service restarted successfully"

# Update/install specific module if specified
if [ -n "$UPGRADE_MODULE" ]; then
    log "Upgrading module: $UPGRADE_MODULE"
    su - odoo -s /bin/bash -c "odoo -d DARC -u $UPGRADE_MODULE --stop-after-init" || warn "Module upgrade failed or completed with warnings"
fi

# Run health check
log "Running post-deployment health check..."
if [ -f "/opt/odoo/deployment/healthcheck.sh" ]; then
    bash /opt/odoo/deployment/healthcheck.sh || error "Health check failed"
else
    warn "Health check script not found, skipping"
fi

log "============================================"
log "✅ Deployment completed successfully"
log "============================================"
log "Deployed at: $(date)"
log "Custom addons path: $CUSTOM_ADDONS_PATH"
[ -n "$UPGRADE_MODULE" ] && log "Upgraded module: $UPGRADE_MODULE"
log "============================================"

exit 0
