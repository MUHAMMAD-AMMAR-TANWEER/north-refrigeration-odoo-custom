#!/bin/bash
#
# North Refrigeration Odoo - Initial Server Setup Script
# Description: Prepares production server for automated deployments
# Usage: sudo bash setup-server.sh
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}North Refrigeration - Server Setup${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    exit 1
fi

# Step 1: Create deployer user
echo -e "${GREEN}[1/6] Creating deployer user...${NC}"
if id "deployer" &>/dev/null; then
    echo "Deployer user already exists"
else
    useradd -m -s /bin/bash deployer
    usermod -aG sudo deployer
    echo -e "${GREEN}✓${NC} Deployer user created"
fi

# Step 2: Create custom addons directory
echo ""
echo -e "${GREEN}[2/6] Creating custom addons directory...${NC}"
mkdir -p /opt/odoo/custom-addons
chown odoo:odoo /opt/odoo/custom-addons
chmod 755 /opt/odoo/custom-addons
echo -e "${GREEN}✓${NC} Directory created: /opt/odoo/custom-addons"

# Step 3: Create deployment scripts directory
echo ""
echo -e "${GREEN}[3/6] Creating deployment directory...${NC}"
mkdir -p /opt/odoo/deployment
chown deployer:deployer /opt/odoo/deployment
chmod 755 /opt/odoo/deployment
echo -e "${GREEN}✓${NC} Directory created: /opt/odoo/deployment"

# Step 4: Create backup directory
echo ""
echo -e "${GREEN}[4/6] Creating backup directory...${NC}"
mkdir -p /var/backups/odoo
chown postgres:postgres /var/backups/odoo
chmod 750 /var/backups/odoo
echo -e "${GREEN}✓${NC} Directory created: /var/backups/odoo"

# Step 5: Configure sudoers for deployer
echo ""
echo -e "${GREEN}[5/6] Configuring sudoers for deployer...${NC}"
cat > /etc/sudoers.d/deployer << 'EOF'
deployer ALL=(ALL) NOPASSWD: /bin/systemctl restart odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl stop odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl start odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl status odoo.service
deployer ALL=(postgres) NOPASSWD: /usr/bin/pg_dump
deployer ALL=(ALL) NOPASSWD: /bin/chown
deployer ALL=(ALL) NOPASSWD: /bin/chmod
deployer ALL=(ALL) NOPASSWD: /bin/mkdir
deployer ALL=(ALL) NOPASSWD: /bin/cp
EOF
chmod 440 /etc/sudoers.d/deployer
echo -e "${GREEN}✓${NC} Sudoers configured"

# Step 6: Update Odoo configuration
echo ""
echo -e "${GREEN}[6/6] Updating Odoo configuration...${NC}"
if grep -q "/opt/odoo/custom-addons" /etc/odoo/odoo.conf; then
    echo "Custom addons path already in configuration"
else
    # Backup original config
    cp /etc/odoo/odoo.conf /etc/odoo/odoo.conf.backup

    # Update addons_path
    sed -i 's|addons_path = \(.*\)|addons_path = \1,/opt/odoo/custom-addons|' /etc/odoo/odoo.conf
    echo -e "${GREEN}✓${NC} Odoo configuration updated"
    echo -e "${YELLOW}Note:${NC} Original config backed up to /etc/odoo/odoo.conf.backup"
fi

# Summary
echo ""
echo -e "${BLUE}============================================${NC}"
echo -e "${GREEN}✓ Server setup complete!${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""
echo "Next steps:"
echo "1. Set up SSH key for deployer user:"
echo -e "   ${YELLOW}ssh-copy-id deployer@\$(hostname -I | awk '{print \$1}')${NC}"
echo ""
echo "2. Copy deployment scripts to /opt/odoo/deployment/:"
echo -e "   ${YELLOW}scp deployment/*.sh deployer@SERVER:/tmp/${NC}"
echo -e "   ${YELLOW}sudo mv /tmp/*.sh /opt/odoo/deployment/${NC}"
echo -e "   ${YELLOW}sudo chmod +x /opt/odoo/deployment/*.sh${NC}"
echo ""
echo "3. Configure GitHub Secrets:"
echo "   - DEPLOY_HOST: $(hostname -I | awk '{print $1}')"
echo "   - DEPLOY_USER: deployer"
echo "   - SSH_PRIVATE_KEY: (your SSH private key)"
echo ""
echo "4. Restart Odoo to apply configuration changes:"
echo -e "   ${YELLOW}systemctl restart odoo${NC}"
echo ""
echo -e "${BLUE}============================================${NC}"
