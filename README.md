# Linux Fundamentals – Semester Project

**Student:** Noor ul Ain
**Roll Number:** 70177735
**Program:** BS Robotics and Artificial Intelligence, 4th Semester
**Institution:** The University of Lahore

A small static personal website (4 linked pages) packaged in a Docker image, deployed to an AWS EC2 Ubuntu instance, with Bash automation (deploy / healthcheck / backup), cron scheduling, and a hardened server.

---

## 1. Project Structure

```
linux-fundamentals-project-70177735/
├── site/
│   ├── index.html
│   ├── about.html
│   ├── projects.html
│   ├── contact.html
│   ├── style.css
│   ├── health.txt
│   └── images/profile.svg
├── scripts/
│   ├── deploy.sh
│   ├── healthcheck.sh
│   └── backup.sh
├── evidence/.gitkeep
├── Dockerfile
├── .dockerignore
├── .gitignore
├── README.md
└── SETUP_GUIDE.pdf
```

---

## 2. Docker – Build & Run Locally

```bash
# From inside the project root
docker build -t noorulain-site:v1.0.0 -t noorulain-site:latest .

docker run -d \
  --name noorulain-site \
  --restart unless-stopped \
  -p 80:80 \
  noorulain-site:v1.0.0

# Verify
docker ps
curl -I http://localhost
curl http://localhost/health.txt   # should print: OK
```

The preferred way is the automation script:

```bash
chmod 750 scripts/*.sh
./scripts/deploy.sh v1.0.0
```

---

## 3. AWS EC2 Deployment (R1 + R2)

1. Launch an **Ubuntu LTS** EC2 instance (t2.micro / t3.micro is enough).
2. Create / reuse a key pair and download the `.pem` file.
3. In the **Security Group**:
   - SSH (TCP 22) — source: **My IP** only.
   - HTTP (TCP 80) — source: `0.0.0.0/0`.
4. On your local machine:
   ```bash
   chmod 400 ~/Downloads/noorulain-key.pem
   ssh -i ~/Downloads/noorulain-key.pem ubuntu@<EC2_PUBLIC_IP>
   ```
5. On the EC2 instance:
   ```bash
   sudo apt update && sudo apt -y upgrade
   sudo apt -y install docker.io git curl
   sudo systemctl enable --now docker
   sudo usermod -aG docker $USER
   exit        # log out, SSH back in for group to take effect
   ```
   After reconnecting:
   ```bash
   git clone https://github.com/<your-github-username>/linux-fundamentals-project-70177735.git
   cd linux-fundamentals-project-70177735
   chmod 750 scripts/*.sh
   ./scripts/deploy.sh v1.0.0
   docker ps
   curl -I http://localhost
   ```
6. Open `http://<EC2_PUBLIC_IP>/` in a browser.

---

## 4. R3 – Automation (healthcheck + backup + cron)

Logs go to `~/logs/`, backups to `~/backups/`.

```bash
./scripts/healthcheck.sh                # should exit 0
docker stop noorulain-site; ./scripts/healthcheck.sh; echo $?   # should exit 1
docker start noorulain-site

./scripts/backup.sh                     # creates ~/backups/site_<ts>.tar.gz

crontab -e
```

Add the two jobs (use the absolute path on EC2):

```
*/5 * * * * /home/ubuntu/linux-fundamentals-project-70177735/scripts/healthcheck.sh >> /home/ubuntu/logs/healthcheck-cron.log 2>&1
0 2 * * *   /home/ubuntu/linux-fundamentals-project-70177735/scripts/backup.sh     >> /home/ubuntu/logs/backup-cron.log     2>&1
```

Verify with `crontab -l` and after a few minutes: `tail ~/logs/healthcheck-cron.log`.

---

## 5. R4 – Server Hardening (8 required items)

> Run each command on the EC2 instance and **save the command + output** (screenshot or text) as evidence.
> Keep your current SSH session open while you change SSH. Open a **second** SSH session and confirm key login works before closing the first one.

### 1. System updates + automatic security updates
```bash
sudo apt update && sudo apt -y upgrade
apt list --upgradable                      # evidence: should be (nearly) empty
sudo apt -y install unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades
cat /etc/apt/apt.conf.d/20auto-upgrades    # evidence: both values "1"
sudo systemctl status unattended-upgrades --no-pager
```

### 2. SSH: no root login, no passwords (safe order)
```bash
sudo sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
# Ubuntu cloud images may override these in drop-in files, so check them too:
sudo grep -ri -E 'passwordauthentication|permitrootlogin' /etc/ssh/sshd_config.d/
sudo sed -i 's/^PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config.d/*.conf 2>/dev/null || true
sudo sshd -t                               # MUST print nothing
sudo systemctl reload ssh
# In a SECOND terminal: ssh -i key.pem ubuntu@<ip>  -> must succeed
sudo sshd -T | grep -E 'permitrootlogin|passwordauthentication'   # evidence: both "no"
```

### 3. UFW: default deny incoming, allow outgoing, only SSH + HTTP
```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp        # SSH FIRST, before enabling
sudo ufw allow 80/tcp
sudo ufw --force enable
sudo ufw status verbose      # evidence
```

### 4. Only needed ports open (Docker can bypass UFW)
```bash
sudo ss -tulpn               # evidence: only 22 and 80 listening publicly
docker ps                    # evidence: only 0.0.0.0:80->80/tcp is published
```
Docker adds its own iptables rules, so a published port can be reachable even if UFW does not allow it. That is why the container publishes **only** port 80 and the AWS Security Group is the first barrier.

### 5. Remove unnecessary packages / disable unused services
```bash
systemctl list-units --type=service --state=running --no-pager > ~/logs/services-before.txt
cat ~/logs/services-before.txt
# Disable/remove only what you understand and do not need. Example:
sudo systemctl disable --now snapd.service snapd.socket snapd.seeded.service 2>/dev/null || true
sudo apt -y autoremove --purge
systemctl list-units --type=service --state=running --no-pager > ~/logs/services-after.txt
diff ~/logs/services-before.txt ~/logs/services-after.txt    # evidence
```
Write a short table in your report: **what** you removed or disabled and **why** (for example: snapd – not needed because the server uses apt and Docker, so it reduces attack surface).

### 6. Login monitoring: failed SSH logins + most active source addresses
```bash
mkdir -p ~/logs
sudo journalctl -u ssh --no-pager | grep -E 'Failed password|Invalid user|authentication failure' | tee -a ~/logs/ssh-failed.log | tail -20
# Top source addresses of failed attempts (grep + awk + sort + uniq -c):
sudo journalctl -u ssh --no-pager | grep -E 'Failed password|Invalid user' \
  | awk '{for(i=1;i<=NF;i++) if($i=="from") print $(i+1)}' \
  | sort | uniq -c | sort -rn | head
```
If your server uses `/var/log/auth.log`, replace the `journalctl` part with `sudo cat /var/log/auth.log`.

### 7. Least privilege: key 400, scripts 750, no secrets
```bash
ls -l ~/Downloads/noorulain-key.pem          # on your laptop: -r-------- (400)
chmod 700 ~/.ssh; chmod 600 ~/.ssh/authorized_keys
chmod 750 ~/linux-fundamentals-project-70177735/scripts/*.sh
ls -l ~/.ssh ~/linux-fundamentals-project-70177735/scripts/
cat .gitignore .dockerignore
git grep -n -i -E 'BEGIN (RSA|OPENSSH)|AKIA|password' || echo "no secrets found"
```

### 8. Lynis audit + apply at least 1 suggestion
```bash
sudo apt -y install lynis
sudo lynis audit system | tee ~/logs/lynis-report.txt
sudo grep hardening_index /var/log/lynis-report.dat   # evidence: index BEFORE
# Pick one "Suggestion" from the report and apply it, for example:
sudo apt -y install libpam-tmpdir
sudo lynis audit system | tail -40                    # index AFTER the change
```
Record the hardening index before and after, and the change you made.

---

## 6. Evidence for Viva

Place screenshots / command outputs in `evidence/` (no secrets, never the `.pem`):

- `01-ec2-instance.png` – instance details (Ubuntu LTS, free-tier type).
- `02-security-group.png` – inbound rules: SSH from My IP only, HTTP 80.
- `03-ssh-key-perms.png` – `ls -l key.pem` and `ssh -i key.pem ubuntu@<ip>`.
- `04-docker-build.png` / `05-docker-images-ps.png` – build output, `docker images`, `docker ps`.
- `06-browser-site.png` – site open at `http://<EC2_PUBLIC_IP>/` (also test from your phone).
- `07-curl-health.png` – `curl -I http://localhost` (200) and `/health.txt` = OK.
- `08-scripts-run.png` – a run of deploy.sh, healthcheck.sh, backup.sh.
- `09-healthcheck-fail.png` – container stopped, `echo $?` = 1.
- `10-crontab-logs.png` – `crontab -l`, log files, `ls -l ~/backups`.
- `11-updates.png` – R4 #1.  `12-sshd-T.png` – R4 #2.  `13-ufw.png` – R4 #3.
- `14-ports.png` – R4 #4.  `15-services-before-after.png` – R4 #5.
- `16-login-monitoring.png` – R4 #6.  `17-permissions.png` – R4 #7.  `18-lynis.png` – R4 #8.
- `19-git-log.png` – `git log --oneline`, `git status`, `cat .gitignore`.

---

## 7. Git Workflow

Commit as you finish each part of the work over the week (site, Dockerfile, scripts, hardening notes, README), with clear messages, for at least 5 commits. Never commit a `.pem`, password or key. Check with `git log --oneline` and `git status`.

---

## 8. Submission

Final SLATE submission consists of:

- `70177735_project_report.pdf` (4 to 6 pages)
- `evidence/` folder with the screenshots above
- Public GitHub repository link, **shared with the instructor** (GitHub → Settings → Collaborators)
- A PDF of screenshots and command outputs (made from `evidence/`)
- EC2 public IP (verified reachable right before viva)
