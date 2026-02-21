# Deployment Guide - North Refrigeration Odoo Custom Modules

This guide explains how to deploy custom Odoo modules to production using the CI/CD pipeline.

## Table of Contents
1. [Deployment Architecture](#deployment-architecture)
2. [Prerequisites](#prerequisites)
3. [Initial Setup](#initial-setup)
4. [Deployment Process](#deployment-process)
5. [Manual Deployment](#manual-deployment)
6. [Rollback Procedures](#rollback-procedures)
7. [Monitoring](#monitoring)
8. [Troubleshooting](#troubleshooting)

---

## Deployment Architecture

### Infrastructure
- **Version Control:** GitHub
- **CI/CD Platform:** GitHub Actions
- **Deployment Strategy:** Rolling deployment with health checks
- **Approval:** Manual approval required for production deployments
- **Rollback:** Automatic on health check failure

### Deployment Flow
```
Developer → Push to Branch → CI Tests → Manual Approval → Deploy → Health Check → Success/Rollback
```

---

## Prerequisites

### Server Requirements
1. **Production Server Prepared:**
   - Odoo 19 installed and running
   - Custom addons directory: `/opt/odoo/custom-addons`
   - Deployment user (`deployer`) created with SSH access
   - Deployment scripts installed in `/opt/odoo/deployment/`

2. **GitHub Repository:**
   - Repository: `north-refrigeration-odoo-custom`
   - GitHub Actions enabled
   - Secrets configured (see below)

### Required GitHub Secrets
Navigate to GitHub → Settings → Secrets and variables → Actions:

| Secret Name | Description | Example Value |
|-------------|-------------|---------------|
| `DEPLOY_HOST` | Production server IP or hostname | `164.90.xxx.xxx` |
| `DEPLOY_USER` | SSH user for deployment | `deployer` |
| `SSH_PRIVATE_KEY` | SSH private key for authentication | (multi-line SSH key) |

---

## Initial Setup

### Step 1: Create Deployment User on Server

SSH into your production server:
```bash
ssh root@YOUR_SERVER_IP
```

Create deployer user:
```bash
# Create user
useradd -m -s /bin/bash deployer
usermod -aG sudo deployer

# Generate SSH key on your local machine
ssh-keygen -t ed25519 -C "deployer@north-refrigeration" -f ~/.ssh/deployer_key

# Copy public key to server
ssh-copy-id -i ~/.ssh/deployer_key.pub deployer@YOUR_SERVER_IP
```

### Step 2: Configure Sudoers for Deployer

Allow deployer to run specific commands without password:
```bash
visudo -f /etc/sudoers.d/deployer
```

Add:
```
deployer ALL=(ALL) NOPASSWD: /bin/systemctl restart odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl stop odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl start odoo.service
deployer ALL=(ALL) NOPASSWD: /bin/systemctl status odoo.service
deployer ALL=(postgres) NOPASSWD: /usr/bin/pg_dump
deployer ALL=(ALL) NOPASSWD: /bin/chown
deployer ALL=(ALL) NOPASSWD: /bin/chmod
deployer ALL=(ALL) NOPASSWD: /bin/mkdir
deployer ALL=(ALL) NOPASSWD: /bin/cp
```

Save and exit. Test:
```bash
su - deployer
sudo systemctl status odoo
```

### Step 3: Create Deployment Directories
```bash
# Custom addons directory
sudo mkdir -p /opt/odoo/custom-addons
sudo chown odoo:odoo /opt/odoo/custom-addons
sudo chmod 755 /opt/odoo/custom-addons

# Deployment scripts directory
sudo mkdir -p /opt/odoo/deployment
sudo chown deployer:deployer /opt/odoo/deployment
sudo chmod 755 /opt/odoo/deployment

# Backup directory
sudo mkdir -p /var/backups/odoo
sudo chown postgres:postgres /var/backups/odoo
sudo chmod 750 /var/backups/odoo
```

### Step 4: Update Odoo Configuration

Edit `/etc/odoo/odoo.conf`:
```bash
sudo nano /etc/odoo/odoo.conf
```

Ensure `addons_path` includes custom addons:
```ini
addons_path = /usr/lib/python3/dist-packages/odoo/addons,/opt/odoo/custom-addons
```

Restart Odoo:
```bash
sudo systemctl restart odoo
```

### Step 5: Configure GitHub Secrets

1. **Get SSH Private Key:**
   ```bash
   cat ~/.ssh/deployer_key
   ```
   Copy the entire content (including BEGIN and END lines)

2. **Add to GitHub:**
   - Go to your repository on GitHub
   - Settings → Secrets and variables → Actions → New repository secret
   - Add `SSH_PRIVATE_KEY` with the private key content
   - Add `DEPLOY_HOST` with your server IP
   - Add `DEPLOY_USER` as `deployer`

### Step 6: Create Production Environment

1. Go to GitHub → Settings → Environments
2. Click "New environment"
3. Name: `production`
4. Add protection rules:
   - ☑ Required reviewers (add yourself or team members)
   - ☑ Wait timer: 0 minutes (or add delay if desired)
5. Save

---

## Deployment Process

### Automated Deployment (Recommended)

#### For Production (Manual Approval Required)

1. **Develop and Test Locally:**
   ```bash
   # Make changes to your custom modules
   cd north-refrigeration-odoo-custom/addons/
   # ... make changes ...
   ```

2. **Commit and Push:**
   ```bash
   git add .
   git commit -m "Add: New custom functionality for X"
   git push origin main
   ```

3. **Trigger Deployment:**
   - Go to GitHub → Actions
   - Select "Deploy to Production" workflow
   - Click "Run workflow"
   - Select branch (usually `main`)
   - Optionally skip backup (NOT recommended)
   - Click "Run workflow"

4. **Review and Approve:**
   - GitHub will run pre-deployment checks
   - You'll receive a notification for approval
   - Review the changes in the workflow
   - Click "Review deployments" → "Approve and deploy"

5. **Monitor Deployment:**
   - Watch the deployment progress in GitHub Actions
   - Deployment includes:
     - Pre-deployment health check
     - Database backup
     - Custom addons sync
     - Odoo service restart
     - Post-deployment health check

6. **Verify:**
   - Visit https://erp-northrefrigeration.com
   - Check that modules are updated
   - Test critical functionality

#### For Version Tags (Automatic Trigger)

Create and push a version tag:
```bash
git tag -a v1.0.0 -m "Release version 1.0.0"
git push origin v1.0.0
```

This automatically triggers the deployment workflow (still requires manual approval).

---

## Manual Deployment

For situations where you need to deploy without GitHub Actions:

### Method 1: Using Deployment Script

SSH to server:
```bash
ssh deployer@YOUR_SERVER_IP
```

Pull latest changes:
```bash
cd /opt/odoo/custom-addons-repo
git pull origin main
```

Run deployment script:
```bash
sudo bash /opt/odoo/deployment/deploy.sh
```

### Method 2: Manual Steps

```bash
# 1. Backup database
sudo bash /opt/odoo/deployment/backup.sh

# 2. Sync custom addons
sudo rsync -av /opt/odoo/custom-addons-repo/addons/ /opt/odoo/custom-addons/

# 3. Set permissions
sudo chown -R odoo:odoo /opt/odoo/custom-addons
sudo chmod -R 755 /opt/odoo/custom-addons

# 4. Restart Odoo
sudo systemctl restart odoo

# 5. Wait and verify
sleep 15
sudo systemctl status odoo

# 6. Health check
sudo bash /opt/odoo/deployment/healthcheck.sh
```

### Deploying Specific Module Updates

If you want to upgrade a specific module:
```bash
sudo bash /opt/odoo/deployment/deploy.sh --module north_refrigeration_base
```

---

## Rollback Procedures

### Automatic Rollback

If health checks fail after deployment, the CI/CD pipeline automatically initiates rollback.

### Manual Rollback

#### Quick Rollback (Restart Only)
```bash
ssh deployer@YOUR_SERVER_IP
sudo bash /opt/odoo/deployment/rollback.sh
```

#### Full Rollback with Database Restore

1. **List available backups:**
   ```bash
   ls -lht /var/backups/odoo/
   ```

2. **Rollback with database restore:**
   ```bash
   sudo bash /opt/odoo/deployment/rollback.sh --restore-db /var/backups/odoo/DARC_20260221_120000.sql
   ```

3. **Verify:**
   ```bash
   sudo bash /opt/odoo/deployment/healthcheck.sh
   ```

#### Git-based Rollback

If custom addons are in git:
```bash
cd /opt/odoo/custom-addons
sudo git log --oneline -10  # Find commit to rollback to
sudo git reset --hard COMMIT_HASH
sudo systemctl restart odoo
```

---

## Monitoring

### Real-time Logs

**Odoo Application Logs:**
```bash
ssh deployer@YOUR_SERVER_IP
tail -f /var/log/odoo/odoo-server.log
```

**Nginx Access Logs:**
```bash
tail -f /var/log/nginx/odoo.access.log
```

**Deployment Logs:**
```bash
tail -f /var/log/odoo/deployment.log
```

### Health Checks

Run health check anytime:
```bash
ssh deployer@YOUR_SERVER_IP
sudo bash /opt/odoo/deployment/healthcheck.sh
```

### Service Status

```bash
# Odoo status
sudo systemctl status odoo

# Database status
sudo systemctl status postgresql

# Nginx status
sudo systemctl status nginx
```

---

## Troubleshooting

### Deployment Fails at Health Check

1. **Check Odoo logs:**
   ```bash
   tail -100 /var/log/odoo/odoo-server.log | grep -i error
   ```

2. **Verify service is running:**
   ```bash
   sudo systemctl status odoo
   ```

3. **Check module dependencies:**
   - Ensure all required modules are installed
   - Check `__manifest__.py` dependencies

4. **Test web interface manually:**
   ```bash
   curl -I http://localhost:8069
   ```

### Permission Denied Errors

```bash
# Fix ownership
sudo chown -R odoo:odoo /opt/odoo/custom-addons

# Fix permissions
sudo find /opt/odoo/custom-addons -type d -exec chmod 755 {} \;
sudo find /opt/odoo/custom-addons -type f -exec chmod 644 {} \;
```

### Module Not Appearing in Odoo

1. **Update apps list:**
   - Odoo UI → Apps → Update Apps List

2. **Check module syntax:**
   ```bash
   python3 -m py_compile /opt/odoo/custom-addons/MODULE_NAME/__manifest__.py
   ```

3. **Verify addons path:**
   ```bash
   grep addons_path /etc/odoo/odoo.conf
   ```

### Database Backup Fails

```bash
# Check PostgreSQL is running
sudo systemctl status postgresql

# Test manual backup
sudo -u postgres pg_dump DARC > /tmp/test_backup.sql

# Check disk space
df -h
```

### SSH Connection Issues

```bash
# Test SSH connection
ssh -i ~/.ssh/deployer_key deployer@YOUR_SERVER_IP

# Check SSH key permissions (on local machine)
chmod 600 ~/.ssh/deployer_key

# Check authorized_keys on server
cat ~/.ssh/authorized_keys
```

---

## Best Practices

### Before Deploying

1. ☑ Test changes in development environment
2. ☑ Run local tests: `python3 -m pytest`
3. ☑ Review code changes in PR
4. ☑ Ensure all tests pass in CI
5. ☑ Get code review approval
6. ☑ Notify team about deployment window

### During Deployment

1. ☑ Monitor deployment logs in GitHub Actions
2. ☑ Keep Odoo logs open in terminal
3. ☑ Be ready to rollback if issues arise
4. ☑ Verify health checks pass

### After Deployment

1. ☑ Test critical functionality
2. ☑ Check for errors in logs
3. ☑ Verify all modules loaded correctly
4. ☑ Update deployment documentation if needed
5. ☑ Notify team of successful deployment

---

## Deployment Checklist

Use this checklist for each production deployment:

```
[ ] Code reviewed and approved
[ ] All CI tests passing
[ ] Development/staging tested
[ ] Database backup verified
[ ] Deployment window communicated
[ ] Deployment triggered
[ ] Manual approval granted
[ ] Health checks passed
[ ] Functionality verified
[ ] Team notified of completion
[ ] Documentation updated (if needed)
```

---

## Emergency Contacts

For production issues:
- System Administrator: [Your Contact]
- DevOps Team: [Team Contact]
- Emergency Hotline: [Emergency Number]

---

## Additional Resources

- [INSTALLATION.md](INSTALLATION.md) - Server setup guide
- [MODULE_DEVELOPMENT.md](MODULE_DEVELOPMENT.md) - Module development guide
- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Odoo Deployment Documentation](https://www.odoo.com/documentation/19.0/administration/deployment.html)
