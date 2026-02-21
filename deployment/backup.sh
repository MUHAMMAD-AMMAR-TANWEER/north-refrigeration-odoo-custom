#!/bin/bash
#
# Odoo Database Backup Script
# Description: Creates PostgreSQL backup with rotation
# Usage: ./backup.sh [--keep DAYS]
#

set -e

# Configuration
DB_NAME="DARC"
DB_USER="postgres"
BACKUP_DIR="/var/backups/odoo"
KEEP_DAYS=7  # Default: keep 7 days of backups
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.sql"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --keep)
            KEEP_DAYS="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--keep DAYS]"
            exit 1
            ;;
    esac
done

echo "========================================="
echo "Odoo Database Backup"
echo "========================================="
echo "Started at: $(date)"
echo "Database: $DB_NAME"
echo "Backup directory: $BACKUP_DIR"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

# Create backup directory if it doesn't exist
if [ ! -d "$BACKUP_DIR" ]; then
    echo "Creating backup directory: $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
    chown postgres:postgres "$BACKUP_DIR"
    chmod 750 "$BACKUP_DIR"
fi

# Check if database exists
if ! su - postgres -c "psql -lqt" | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
    echo -e "${RED}Error: Database '$DB_NAME' not found${NC}"
    exit 1
fi

# Create backup
echo "Creating backup..."
su - postgres -c "pg_dump $DB_NAME" > "$BACKUP_FILE"

# Verify backup was created
if [ ! -f "$BACKUP_FILE" ]; then
    echo -e "${RED}Error: Backup file was not created${NC}"
    exit 1
fi

# Get backup size
BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)

echo -e "${GREEN}✓${NC} Backup created successfully"
echo "  File: $BACKUP_FILE"
echo "  Size: $BACKUP_SIZE"

# Compress backup (optional, uncomment if needed)
# echo "Compressing backup..."
# gzip "$BACKUP_FILE"
# BACKUP_FILE="${BACKUP_FILE}.gz"
# BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
# echo -e "${GREEN}✓${NC} Backup compressed"
# echo "  File: $BACKUP_FILE"
# echo "  Size: $BACKUP_SIZE"

# Rotate old backups
echo ""
echo "Rotating old backups (keeping last $KEEP_DAYS days)..."
cd "$BACKUP_DIR"

# Count total backups before rotation
TOTAL_BEFORE=$(ls -1 ${DB_NAME}_*.sql 2>/dev/null | wc -l || echo 0)

# Remove backups older than KEEP_DAYS
find "$BACKUP_DIR" -name "${DB_NAME}_*.sql" -type f -mtime +${KEEP_DAYS} -delete 2>/dev/null || true
# Also remove compressed backups if they exist
find "$BACKUP_DIR" -name "${DB_NAME}_*.sql.gz" -type f -mtime +${KEEP_DAYS} -delete 2>/dev/null || true

# Count total backups after rotation
TOTAL_AFTER=$(ls -1 ${DB_NAME}_*.sql ${DB_NAME}_*.sql.gz 2>/dev/null | wc -l || echo 0)
REMOVED=$((TOTAL_BEFORE - TOTAL_AFTER + 1))  # +1 for the new backup

if [ $REMOVED -gt 0 ]; then
    echo -e "${GREEN}✓${NC} Removed $REMOVED old backup(s)"
fi

echo "  Total backups: $TOTAL_AFTER"
echo ""

# List recent backups
echo "Recent backups:"
ls -lht "${DB_NAME}"_*.sql "${DB_NAME}"_*.sql.gz 2>/dev/null | head -5 | awk '{print "  " $9 " (" $5 ")"}'

echo ""
echo "========================================="
echo -e "${GREEN}Backup completed successfully${NC}"
echo "========================================="
echo "Completed at: $(date)"
echo "Latest backup: $BACKUP_FILE"
echo "========================================="

exit 0
