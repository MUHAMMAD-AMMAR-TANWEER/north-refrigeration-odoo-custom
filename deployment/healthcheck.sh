#!/bin/bash
#
# Odoo Health Check Script
# Description: Verifies Odoo is running and healthy
# Exit Code: 0 = Healthy, 1 = Unhealthy
#

set -e

# Configuration
ODOO_SERVICE="odoo.service"
ODOO_WEB_PORT=8069
ODOO_HOST="localhost"
MAX_RETRIES=6
RETRY_DELAY=5

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Counters
CHECKS_PASSED=0
CHECKS_FAILED=0

check_pass() {
    echo -e "${GREEN}✓${NC} $1"
    ((CHECKS_PASSED++))
}

check_fail() {
    echo -e "${RED}✗${NC} $1"
    ((CHECKS_FAILED++))
}

check_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
}

echo "========================================="
echo "Odoo Health Check"
echo "========================================="
echo "Started at: $(date)"
echo ""

# Check 1: Service Status
echo "[1/5] Checking Odoo service status..."
if systemctl is-active --quiet "$ODOO_SERVICE"; then
    check_pass "Odoo service is running"
else
    check_fail "Odoo service is not running"
    systemctl status "$ODOO_SERVICE" --no-pager || true
fi

# Check 2: Service Enabled
echo ""
echo "[2/5] Checking if service is enabled..."
if systemctl is-enabled --quiet "$ODOO_SERVICE"; then
    check_pass "Odoo service is enabled (will start on boot)"
else
    check_warn "Odoo service is not enabled for auto-start"
fi

# Check 3: Process Check
echo ""
echo "[3/5] Checking Odoo processes..."
ODOO_PROCS=$(pgrep -f "odoo" | wc -l)
if [ "$ODOO_PROCS" -gt 0 ]; then
    check_pass "Found $ODOO_PROCS Odoo process(es)"
else
    check_fail "No Odoo processes found"
fi

# Check 4: Web Interface with retries
echo ""
echo "[4/5] Checking web interface accessibility..."
WEB_OK=false

for i in $(seq 1 $MAX_RETRIES); do
    if curl -sf -o /dev/null -w "%{http_code}" "http://${ODOO_HOST}:${ODOO_WEB_PORT}" > /dev/null 2>&1; then
        WEB_OK=true
        check_pass "Web interface is accessible on port $ODOO_WEB_PORT"
        break
    else
        if [ $i -lt $MAX_RETRIES ]; then
            echo "  Retry $i/$MAX_RETRIES... waiting ${RETRY_DELAY}s"
            sleep $RETRY_DELAY
        fi
    fi
done

if [ "$WEB_OK" = false ]; then
    check_fail "Web interface not accessible after $MAX_RETRIES attempts"
fi

# Check 5: Database Connectivity
echo ""
echo "[5/5] Checking database connectivity..."
if su - postgres -c "psql -lqt" | cut -d \| -f 1 | grep -qw DARC; then
    check_pass "Database 'DARC' exists and is accessible"
else
    check_fail "Cannot access database 'DARC'"
fi

# Check PostgreSQL service
if systemctl is-active --quiet postgresql; then
    check_pass "PostgreSQL service is running"
else
    check_fail "PostgreSQL service is not running"
fi

# Log file check
echo ""
echo "Checking recent log entries..."
if [ -f "/var/log/odoo/odoo-server.log" ]; then
    ERROR_COUNT=$(tail -n 50 /var/log/odoo/odoo-server.log 2>/dev/null | grep -ci "error" || true)
    CRITICAL_COUNT=$(tail -n 50 /var/log/odoo/odoo-server.log 2>/dev/null | grep -ci "critical" || true)

    if [ "$ERROR_COUNT" -gt 0 ] || [ "$CRITICAL_COUNT" -gt 0 ]; then
        check_warn "Found $ERROR_COUNT error(s) and $CRITICAL_COUNT critical message(s) in recent logs"
        echo "  Recent errors:"
        tail -n 50 /var/log/odoo/odoo-server.log 2>/dev/null | grep -i "error\|critical" | tail -n 3 || true
    else
        check_pass "No recent errors in logs"
    fi
else
    check_warn "Log file not found: /var/log/odoo/odoo-server.log"
fi

# Summary
echo ""
echo "========================================="
echo "Health Check Summary"
echo "========================================="
echo "Checks passed: $CHECKS_PASSED"
echo "Checks failed: $CHECKS_FAILED"
echo "Completed at: $(date)"
echo "========================================="

# Exit with appropriate code
if [ $CHECKS_FAILED -eq 0 ]; then
    echo -e "${GREEN}Status: HEALTHY${NC}"
    exit 0
else
    echo -e "${RED}Status: UNHEALTHY${NC}"
    echo "Please investigate the failed checks above"
    exit 1
fi
