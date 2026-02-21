#!/bin/bash
#
# Odoo Rollback Script
# Description: Rolls back to previous deployment state
# Usage: ./rollback.sh [--restore-db BACKUP_FILE]
#

set -e

# Configuration
CUSTOM_ADDONS_PATH="/opt/odoo/custom-addons"
ODOO_SERVICE="odoo.service"
BACKUP_DIR="/var/backups/odoo"
DB_NAME="DARC"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

RESTORE_DB=""

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --restore-db)
            RESTORE_DB="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--restore-db BACKUP_FILE]"
            exit 1
            ;;
    esac
done

echo "========================================="
echo -e "${YELLOW}Odoo Rollback Procedure${NC}"
echo "========================================="
echo "Started at: $(date)"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

# Confirm rollback
echo -e "${YELLOW}WARNING: This will rollback your Odoo deployment${NC}"
if [ -n "$RESTORE_DB" ]; then
    echo -e "${YELLOW}WARNING: Database will be restored from: $RESTORE_DB${NC}"
fi
echo ""
read -p "Are you sure you want to continue? (yes/no): " -r
if [[ ! $REPLY =~ ^yes$ ]]; then
    echo "Rollback cancelled"
    exit 0
fi

echo ""
echo "Starting rollback procedure..."

# Step 1: Stop Odoo service
echo ""
echo "[1/4] Stopping Odoo service..."
systemctl stop "$ODOO_SERVICE"
echo -e "${GREEN}✓${NC} Service stopped"

# Step 2: Restore database if specified
if [ -n "$RESTORE_DB" ]; then
    echo ""
    echo "[2/4] Restoring database from backup..."

    if [ ! -f "$RESTORE_DB" ]; then
        echo -e "${RED}Error: Backup file not found: $RESTORE_DB${NC}"
        echo "Attempting to restart service..."
        systemctl start "$ODOO_SERVICE"
        exit 1
    fi

    # Check if file is gzipped
    if [[ "$RESTORE_DB" == *.gz ]]; then
        echo "Decompressing backup..."
        gunzip -c "$RESTORE_DB" | su - postgres -c "psql $DB_NAME"
    else
        su - postgres -c "psql $DB_NAME" < "$RESTORE_DB"
    fi

    echo -e "${GREEN}✓${NC} Database restored from: $RESTORE_DB"
else
    echo ""
    echo "[2/4] Skipping database restore (no backup file specified)"
    echo "  To restore database, use: --restore-db /path/to/backup.sql"
fi

# Step 3: Rollback custom addons (if using git)
echo ""
echo "[3/4] Checking custom addons rollback..."
if [ -d "${CUSTOM_ADDONS_PATH}/.git" ]; then
    echo "Git repository detected in custom addons"
    cd "$CUSTOM_ADDONS_PATH"

    # Get previous commit
    PREVIOUS_COMMIT=$(git log --oneline -2 | tail -1 | cut -d' ' -f1)

    if [ -n "$PREVIOUS_COMMIT" ]; then
        echo "Rolling back to commit: $PREVIOUS_COMMIT"
        git reset --hard "$PREVIOUS_COMMIT"
        echo -e "${GREEN}✓${NC} Custom addons rolled back to previous commit"
    else
        echo -e "${YELLOW}⚠${NC} No previous commit found, skipping git rollback"
    fi
else
    echo -e "${YELLOW}⚠${NC} No git repository in custom addons directory"
    echo "  Manual restoration may be required for custom modules"
fi

# Step 4: Restart Odoo service
echo ""
echo "[4/4] Restarting Odoo service..."
systemctl start "$ODOO_SERVICE"

# Wait for service to start
echo "Waiting for service to start (15 seconds)..."
sleep 15

# Verify service started
if systemctl is-active --quiet "$ODOO_SERVICE"; then
    echo -e "${GREEN}✓${NC} Service started successfully"
else
    echo -e "${RED}✗${NC} Service failed to start"
    echo "Checking service status..."
    systemctl status "$ODOO_SERVICE" --no-pager || true
    exit 1
fi

# Run health check if available
echo ""
echo "Running health check..."
if [ -f "/opt/odoo/deployment/healthcheck.sh" ]; then
    if bash /opt/odoo/deployment/healthcheck.sh; then
        echo -e "${GREEN}✓${NC} Health check passed"
    else
        echo -e "${RED}✗${NC} Health check failed"
        echo "Please investigate the issues"
        exit 1
    fi
else
    # Basic health check
    if curl -sf http://localhost:8069 > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Web interface is accessible"
    else
        echo -e "${YELLOW}⚠${NC} Web interface may not be accessible yet"
    fi
fi

echo ""
echo "========================================="
echo -e "${GREEN}Rollback completed${NC}"
echo "========================================="
echo "Completed at: $(date)"
[ -n "$RESTORE_DB" ] && echo "Database restored from: $RESTORE_DB"
echo "========================================="
echo ""
echo "Next steps:"
echo "1. Verify Odoo is functioning correctly"
echo "2. Check recent logs: tail -f /var/log/odoo/odoo-server.log"
echo "3. Access web interface: https://erp-northrefrigeration.com"
echo ""

exit 0
