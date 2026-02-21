# Troubleshooting Guide

Common issues and solutions for North Refrigeration Odoo ERP.

## Table of Contents
1. [Odoo Service Issues](#odoo-service-issues)
2. [Database Problems](#database-problems)
3. [Web Access Issues](#web-access-issues)
4. [Module Installation](#module-installation)
5. [Performance Issues](#performance-issues)
6. [Deployment Issues](#deployment-issues)

---

## Odoo Service Issues

### Service Won't Start

**Symptoms:** `systemctl start odoo` fails or service immediately stops

**Solutions:**

1. **Check logs:**
   ```bash
   journalctl -u odoo -n 50
   tail -100 /var/log/odoo/odoo-server.log
   ```

2. **Test configuration:**
   ```bash
   odoo -c /etc/odoo/odoo.conf --test-enable --stop-after-init
   ```

3. **Check file permissions:**
   ```bash
   ls -la /etc/odoo/odoo.conf
   # Should be: -rw-r----- root odoo
   chown root:odoo /etc/odoo/odoo.conf
   chmod 640 /etc/odoo/odoo.conf
   ```

4. **Verify database connection:**
   ```bash
   su - postgres -c "psql DARC"
   ```

### Service Crashes Frequently

**Check memory usage:**
```bash
free -h
htop
```

**Reduce workers:**
Edit `/etc/odoo/odoo.conf`:
```ini
workers = 2  # Reduce from 4
limit_memory_hard = 1342177280  # 1.25 GB
```

**Check for module errors:**
```bash
grep -i "traceback\|error" /var/log/odoo/odoo-server.log
```

---

## Database Problems

### Cannot Connect to Database

**Check PostgreSQL is running:**
```bash
systemctl status postgresql
```

**Test connection:**
```bash
su - postgres -c "psql -l"
```

**Verify credentials in odoo.conf:**
```bash
grep -E "db_user|db_password|db_name" /etc/odoo/odoo.conf
```

**Check pg_hba.conf:**
```bash
cat /etc/postgresql/16/main/pg_hba.conf | grep odoo
```

Should have:
```
local   all             odoo                                    md5
```

### Database Too Large

**Check size:**
```bash
su - postgres -c "psql -c \"SELECT pg_database.datname, pg_size_pretty(pg_database_size(pg_database.datname)) FROM pg_database;\""
```

**Vacuum database:**
```bash
su - postgres -c "vacuumdb -d DARC --analyze --verbose"
```

**Clean up old records (in Odoo):**
- Settings → Technical → Database Structure → Database Cleanup

---

## Web Access Issues

### 502 Bad Gateway

**Cause:** Nginx can't reach Odoo

**Solutions:**

1. **Check Odoo is running:**
   ```bash
   systemctl status odoo
   curl http://localhost:8069
   ```

2. **Check Nginx error log:**
   ```bash
   tail -f /var/log/nginx/odoo.error.log
   ```

3. **Restart services:**
   ```bash
   systemctl restart odoo
   systemctl restart nginx
   ```

### SSL Certificate Issues

**Check certificate:**
```bash
certbot certificates
```

**Renew if needed:**
```bash
certbot renew
systemctl reload nginx
```

**Test auto-renewal:**
```bash
certbot renew --dry-run
```

### Can't Access from External IP

**Check firewall:**
```bash
ufw status
```

Should allow:
```
80/tcp    ALLOW   Anywhere
443/tcp   ALLOW   Anywhere
```

**Check Nginx is listening:**
```bash
netstat -tlnp | grep nginx
```

---

## Module Installation

### Module Not Appearing

1. **Update apps list:**
   - Apps → Update Apps List

2. **Check module syntax:**
   ```bash
   cd /opt/odoo/custom-addons/MODULE_NAME
   python3 -m py_compile __manifest__.py
   ```

3. **Check addons path:**
   ```bash
   grep addons_path /etc/odoo/odoo.conf
   ```

4. **Restart Odoo:**
   ```bash
   systemctl restart odoo
   ```

### Module Installation Fails

**Check dependencies:**
```python
# In __manifest__.py
'depends': ['base', 'sale'],  # All must be installed
```

**Check logs during install:**
```bash
tail -f /var/log/odoo/odoo-server.log
```

**Common errors:**
- Missing Python dependencies: Install with `pip`
- Syntax errors: Run `python3 -m py_compile file.py`
- Permission issues: `chown -R odoo:odoo /opt/odoo/custom-addons`

### Module Won't Upgrade

**Force upgrade:**
```bash
odoo -d DARC -u module_name --stop-after-init
```

**Clear cache:**
- Restart browser
- Clear Odoo cache: Settings → Technical → Clear Assets

**Uninstall and reinstall:**
- Apps → Search module → Uninstall
- Update Apps List
- Install again

---

## Performance Issues

### Slow Loading Times

**Enable developer mode and check:**
- Settings → Activate Developer Mode
- Click on bug icon → Performance

**Optimize workers:**
```ini
# In /etc/odoo/odoo.conf
workers = 4  # Adjust based on CPU cores
max_cron_threads = 1
```

**Check database queries:**
```bash
# Enable query logging
# In postgresql.conf:
log_statement = 'all'
log_duration = on
```

**Add database indexes:**
```python
# In model definition
field_name = fields.Char(index=True)
```

### High Memory Usage

**Check current usage:**
```bash
ps aux | grep odoo
free -h
```

**Reduce limits:**
```ini
# In /etc/odoo/odoo.conf
limit_memory_hard = 1342177280
limit_memory_soft = 1073741824
workers = 2
```

**Check for memory leaks:**
```bash
# Monitor over time
watch -n 5 'ps aux | grep odoo | grep -v grep'
```

---

## Deployment Issues

### Deployment Fails in GitHub Actions

**Check workflow logs:**
- GitHub → Actions → Select failed run → View details

**Common issues:**
1. **SSH connection fails:**
   - Verify `SSH_PRIVATE_KEY` secret
   - Check server firewall
   - Test: `ssh deployer@SERVER_IP`

2. **Permission denied:**
   - Check sudoers configuration
   - Verify deployer user permissions

3. **Health check fails:**
   - SSH to server
   - Run manually: `sudo bash /opt/odoo/deployment/healthcheck.sh`

### Manual Deployment Fails

**Check deployment logs:**
```bash
tail -f /var/log/odoo/deployment.log
```

**Verify permissions:**
```bash
ls -la /opt/odoo/custom-addons
# Should be owned by odoo:odoo
```

**Test deployment script:**
```bash
sudo bash -x /opt/odoo/deployment/deploy.sh
```

### Rollback Doesn't Work

**Manual rollback:**
```bash
# Stop Odoo
systemctl stop odoo

# Restore database
su - postgres -c "psql DARC" < /var/backups/odoo/BACKUP_FILE.sql

# Start Odoo
systemctl start odoo
```

**Check backup integrity:**
```bash
head -20 /var/backups/odoo/BACKUP_FILE.sql
# Should show PostgreSQL dump header
```

---

## Emergency Procedures

### Complete System Failure

1. **Stop all services:**
   ```bash
   systemctl stop odoo
   systemctl stop nginx
   ```

2. **Check disk space:**
   ```bash
   df -h
   # If full, clean up logs
   find /var/log -name "*.log" -type f -size +100M
   ```

3. **Restore from backup:**
   ```bash
   su - postgres -c "dropdb DARC"
   su - postgres -c "createdb -O odoo DARC"
   su - postgres -c "psql DARC" < /var/backups/odoo/LATEST_BACKUP.sql
   ```

4. **Start services:**
   ```bash
   systemctl start postgresql
   systemctl start odoo
   systemctl start nginx
   ```

### Data Corruption

1. **Stop Odoo:**
   ```bash
   systemctl stop odoo
   ```

2. **Backup current state:**
   ```bash
   su - postgres -c "pg_dump DARC" > /tmp/corrupted_backup.sql
   ```

3. **Check database integrity:**
   ```bash
   su - postgres -c "psql DARC -c 'REINDEX DATABASE DARC;'"
   ```

4. **Restore from known good backup if needed**

---

## Getting Help

1. **Check documentation:**
   - [INSTALLATION.md](INSTALLATION.md)
   - [DEPLOYMENT.md](DEPLOYMENT.md)
   - [MODULE_DEVELOPMENT.md](MODULE_DEVELOPMENT.md)

2. **Search logs:**
   ```bash
   grep -r "ERROR" /var/log/odoo/
   grep -r "CRITICAL" /var/log/odoo/
   ```

3. **Odoo Community:**
   - [Official Forum](https://www.odoo.com/forum)
   - [Documentation](https://www.odoo.com/documentation/19.0/)

4. **Contact Team:**
   - System Administrator
   - Development Team
   - Open GitHub issue

---

## Useful Commands Reference

```bash
# Service management
systemctl status odoo
systemctl start odoo
systemctl stop odoo
systemctl restart odoo
systemctl enable odoo

# Logs
tail -f /var/log/odoo/odoo-server.log
journalctl -u odoo -f
tail -f /var/log/nginx/odoo.error.log

# Database
su - postgres -c "psql DARC"
su - postgres -c "pg_dump DARC" > backup.sql
su - postgres -c "psql DARC" < backup.sql

# File permissions
chown -R odoo:odoo /opt/odoo/custom-addons
chmod -R 755 /opt/odoo/custom-addons

# Health checks
curl -I http://localhost:8069
bash /opt/odoo/deployment/healthcheck.sh

# Resource monitoring
htop
df -h
free -h
du -sh /var/lib/postgresql/
```
