# North Refrigeration - Odoo Custom Modules

Custom Odoo 19 modules and deployment configuration for North Refrigeration ERP system.

## 🚀 Quick Start

### For Developers

1. **Clone the repository:**
   ```bash
   git clone https://github.com/forgecloudify/north-refrigeration-odoo-custom.git
   cd north-refrigeration-odoo-custom
   ```

2. **Install additional dependencies (if any):**
   ```bash
   pip install -r requirements.txt
   ```

3. **Deploy custom modules to your Odoo instance:**
   ```bash
   cp -r addons/* /opt/odoo/custom-addons/
   sudo systemctl restart odoo
   ```

4. **Update module list in Odoo:**
   - Access Odoo web interface
   - Apps → Update Apps List
   - Search and install your custom modules

### For System Administrators

See the comprehensive guides:
- **[Installation Guide](docs/INSTALLATION.md)** - Complete Odoo 19 setup from scratch
- **[Deployment Guide](docs/DEPLOYMENT.md)** - CI/CD and deployment procedures
- **[Module Development](docs/MODULE_DEVELOPMENT.md)** - Creating custom modules

---

## 📁 Repository Structure

```
north-refrigeration-odoo-custom/
├── .github/workflows/       # GitHub Actions CI/CD pipelines
│   ├── ci-tests.yml        # Automated testing on PRs
│   └── deploy-production.yml # Production deployment workflow
├── addons/                  # Custom Odoo modules
│   └── north_refrigeration_base/  # Example base module
├── config/                  # Configuration templates
│   ├── odoo.conf.template
│   └── nginx.conf.template
├── deployment/              # Deployment scripts
│   ├── deploy.sh           # Main deployment script
│   ├── healthcheck.sh      # Health verification
│   ├── backup.sh           # Database backup
│   └── rollback.sh         # Rollback procedure
├── docs/                    # Documentation
│   ├── INSTALLATION.md     # Complete installation guide
│   ├── DEPLOYMENT.md       # Deployment procedures
│   └── MODULE_DEVELOPMENT.md # Module development guide
├── scripts/                 # Utility scripts
└── README.md               # This file
```

---

## 🔧 Production Environment

- **Server:** DigitalOcean Droplet (4vCPU, 8GB RAM)
- **OS:** Ubuntu 24.04 LTS
- **Odoo Version:** 19.0 Community Edition
- **Database:** PostgreSQL 16
- **Web Server:** Nginx with SSL/TLS (Let's Encrypt)
- **Domain:** https://erp-northrefrigeration.com

---

## 🤖 CI/CD Pipeline

### Workflow

```
Developer Push → CI Tests → Manual Approval → Deploy → Health Check → Success/Rollback
```

### Features

- ✅ Automated testing on pull requests
- ✅ Manual approval required for production
- ✅ Automatic database backup before deployment
- ✅ Health checks after deployment
- ✅ Automatic rollback on failure
- ✅ Deployment via GitHub Actions

### Deployment

**Automated (Recommended):**
1. Push changes to `main` branch
2. Go to GitHub Actions
3. Run "Deploy to Production" workflow
4. Approve deployment when prompted

**Manual:**
```bash
ssh deployer@YOUR_SERVER
cd /opt/odoo/custom-addons-repo
git pull
sudo bash /opt/odoo/deployment/deploy.sh
```

See [DEPLOYMENT.md](docs/DEPLOYMENT.md) for detailed instructions.

---

## 📦 Custom Modules

### Currently Available

| Module | Description | Status |
|--------|-------------|--------|
| `north_refrigeration_base` | Base module with core customizations | ✅ Active |

### Adding New Modules

1. Create module structure:
   ```bash
   cd addons
   mkdir my_new_module
   cd my_new_module
   # Create __init__.py, __manifest__.py, etc.
   ```

2. See [MODULE_DEVELOPMENT.md](docs/MODULE_DEVELOPMENT.md) for detailed guide

3. Test locally, commit, and push

4. Deploy via CI/CD pipeline

---

## 🧪 Testing

### Run Tests Locally

```bash
# Test specific module
odoo -d test_db -i module_name --test-enable --stop-after-init

# Run all custom module tests
for module in addons/*/; do
    module_name=$(basename "$module")
    odoo -d test_db -i "$module_name" --test-enable --stop-after-init
done
```

### CI Tests

Tests run automatically on:
- Pull requests to `main` or `develop`
- Pushes to `develop` branch

View test results in GitHub Actions.

---

## 🔒 Security

### Secrets Management

The following secrets are configured in GitHub Actions:
- `DEPLOY_HOST` - Production server IP
- `DEPLOY_USER` - Deployment user (SSH)
- `SSH_PRIVATE_KEY` - SSH private key for authentication

**Never commit:**
- Database passwords
- API keys
- SSH private keys
- Master passwords

Use `.env.example` as a template for local environment variables.

### Access Control

- Production deployments require manual approval
- Only authorized team members can approve deployments
- SSH key authentication enforced (no password auth)
- Firewall configured (UFW) to allow only necessary ports

---

## 📚 Documentation

| Document | Description |
|----------|-------------|
| [INSTALLATION.md](docs/INSTALLATION.md) | Complete Odoo 19 installation guide for new servers |
| [DEPLOYMENT.md](docs/DEPLOYMENT.md) | Deployment procedures and CI/CD setup |
| [MODULE_DEVELOPMENT.md](docs/MODULE_DEVELOPMENT.md) | Guide for developing custom Odoo modules |

---

## 🛠️ Development Workflow

### 1. Create Feature Branch
```bash
git checkout -b feature/my-new-feature
```

### 2. Make Changes
- Develop custom modules in `addons/`
- Add tests in `addons/module_name/tests/`
- Update documentation if needed

### 3. Test Locally
```bash
# Install module in dev environment
odoo -d dev_db -i my_module --test-enable

# Run tests
odoo -d test_db -i my_module --test-enable --stop-after-init
```

### 4. Commit and Push
```bash
git add .
git commit -m "Add: Feature description"
git push origin feature/my-new-feature
```

### 5. Create Pull Request
- Open PR on GitHub
- Wait for CI tests to pass
- Request code review
- Merge after approval

### 6. Deploy to Production
- Trigger deployment via GitHub Actions
- Approve when prompted
- Monitor deployment
- Verify functionality

---

## 🔄 Backup and Recovery

### Automated Backups

Database backups are created automatically:
- **When:** Before each deployment
- **Location:** `/var/backups/odoo/`
- **Retention:** 7 days (configurable)

### Manual Backup

```bash
ssh deployer@YOUR_SERVER
sudo bash /opt/odoo/deployment/backup.sh
```

### Restore from Backup

```bash
sudo bash /opt/odoo/deployment/rollback.sh --restore-db /var/backups/odoo/DARC_TIMESTAMP.sql
```

---

## 🐛 Troubleshooting

### Module Not Appearing

1. Update apps list in Odoo: Apps → Update Apps List
2. Check module syntax: `python3 -m py_compile __manifest__.py`
3. Verify addons path in `/etc/odoo/odoo.conf`
4. Check Odoo logs: `tail -f /var/log/odoo/odoo-server.log`

### Deployment Fails

1. Check GitHub Actions logs
2. SSH to server and check: `sudo systemctl status odoo`
3. Run health check: `sudo bash /opt/odoo/deployment/healthcheck.sh`
4. Review Odoo logs for errors

### Performance Issues

1. Check worker configuration in `/etc/odoo/odoo.conf`
2. Monitor resource usage: `htop` or `top`
3. Check database size and indexes
4. Review slow query logs

See [DEPLOYMENT.md](docs/DEPLOYMENT.md#troubleshooting) for more troubleshooting tips.

---

## 🤝 Contributing

### Code Style

- Follow [Odoo's coding guidelines](https://www.odoo.com/documentation/19.0/contributing/development/coding_guidelines.html)
- Use 4 spaces for indentation
- Add docstrings to functions and classes
- Write meaningful commit messages

### Pull Request Process

1. Create feature branch from `develop`
2. Make your changes
3. Add/update tests
4. Ensure all tests pass
5. Update documentation
6. Submit pull request
7. Wait for review and approval

---

## 📞 Support

- **System Administrator:** [Contact]
- **Development Team:** [Team Contact]
- **Documentation:** See [docs/](docs/) directory
- **Issues:** Open an issue in this repository

---

## 📄 License

LGPL-3 (same as Odoo)

---

## 🔗 Useful Links

- [Odoo 19 Documentation](https://www.odoo.com/documentation/19.0/)
- [Odoo Community](https://www.odoo.com/forum)
- [GitHub Actions Docs](https://docs.github.com/en/actions)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/16/)

---

## 📝 Changelog

### v1.0.0 (2026-02-21)
- Initial repository setup
- Created `north_refrigeration_base` module
- Implemented CI/CD pipeline
- Added comprehensive documentation
- Configured automated deployments

---

Made with ❤️ by North Refrigeration Team
