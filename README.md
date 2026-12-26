# Ansible Automation Installer

Automated installation of **Ansible** and **Semaphore UI** for Linux server automation and centralized infrastructure management.

This repository provides two installation scripts:

1. `install_ansible.sh` – Installs Ansible on supported Linux distributions.
2. `install-semaphore.sh` – Installs Semaphore UI on Ubuntu 24.04 with MariaDB as the database backend.

The goal is to make it easy to prepare an Ansible control node and manage multiple Linux servers through a web-based automation interface.

---

# 1. Overview

## What is Ansible?

Ansible is an open-source automation platform used for:

- Linux server administration
- Configuration management
- Application deployment
- Package installation
- User and SSH management
- Security configuration
- Database automation
- Infrastructure automation

Ansible uses an agentless architecture. It connects to managed Linux servers using SSH and executes tasks remotely.

## What is Semaphore UI?

Semaphore UI is a web-based interface for managing and executing Ansible automation.

It provides a graphical interface for:

- Managing inventories
- Managing SSH keys
- Creating automation projects
- Executing playbooks
- Managing task templates
- Scheduling automation
- Viewing execution logs

Semaphore UI makes Ansible automation easier to organize and operate.

---

# 2. Repository Structure

```text
ansible-automation-installer/
│
├── README.md
│
├── install_ansible.sh
│
├── install-semaphore.sh
│
├── LICENSE
│
└── .gitignore
```

Both installers are independent and can be executed separately.

---

# 3. Architecture

## Ansible Architecture

Ansible uses a control-node and managed-node architecture.

```text
              ADMINISTRATOR
                    |
                    |
             CONTROL NODE
                    |
              ANSIBLE CORE
                    |
              INVENTORY
                    |
              PLAYBOOKS
                    |
               SSH / SFTP
                    |
       +------------+------------+
       |            |            |
       v            v            v
    SERVER 1     SERVER 2     SERVER 3
       |            |            |
     Ubuntu       Ubuntu       Ubuntu
       |            |            |
     Nginx       PostgreSQL    Redis
```

## Semaphore UI Architecture

Semaphore UI provides a web interface for running Ansible automation.

```text
             ADMINISTRATOR
                    |
                    v
                WEB BROWSER
                    |
                    v
               SEMAPHORE UI
                    |
              +-----+------+
              |            |
              v            v
           MARIADB      ANSIBLE
              |            |
              |         INVENTORY
              |            |
              |         PLAYBOOKS
              |            |
              |          SSH
              |            |
              |     +------+------+
              |     |      |      |
              |     v      v      v
              |   WEB1    DB1    APP1
              |
              v
         TASK / PROJECT
          METADATA
```

**Important:** Semaphore UI is the orchestration interface. Ansible performs the actual configuration and automation on managed servers.

---

# 4. Installation Requirements

## Ansible Installer

Supported distribution families in the script:

| Distribution | Installation method |
|---|---|
| Ubuntu | APT |
| Debian | APT |
| Amazon Linux 2023 | DNF |
| Amazon Linux 2 | amazon-linux-extras |
| Fedora | DNF |
| RHEL | DNF / YUM |
| Rocky Linux | DNF |
| AlmaLinux | DNF |
| Oracle Linux | DNF |
| SUSE / SLES | Zypper |
| Arch Linux | Pacman |
| Alpine Linux | APK |
| Gentoo | Portage |
| Void Linux | XBPS |

The script attempts native package installation first. If the distribution is unsupported or native installation fails, it attempts a Python virtual environment installation.

## Semaphore Installer

| Requirement | Configuration |
|---|---|
| Operating system | Ubuntu 24.04 |
| Architecture | AMD64 / ARM64 |
| Database | MariaDB |
| Web interface | HTTP |
| Default port | 3000 |
| Service manager | systemd |
| Ansible | Installed automatically |
| Python | Installed automatically |
| Git | Installed automatically |
| SSH | OpenSSH client |
| Database client | MariaDB / MySQL client |

---

# 5. Install Ansible

## Step 1: Download the repository

```bash
git clone https://github.com/YOUR_USERNAME/ansible-automation-installer.git

cd ansible-automation-installer
```

## Step 2: Make the script executable

```bash
chmod +x install_ansible.sh
```

## Step 3: Install Ansible

```bash
sudo ./install_ansible.sh
```

The installer:

1. Checks root privileges.
2. Detects the Linux distribution.
3. Reads `/etc/os-release`.
4. Attempts installation using the distribution package manager.
5. Uses Python virtual environment installation as a fallback.
6. Installs Ansible.
7. Verifies the installation.

## Force Python virtual environment installation

```bash
sudo ./install_ansible.sh --pip
```

When using this method, Ansible is installed into:

```text
/opt/ansible-venv/
```

Command-line executables are linked into:

```text
/usr/local/bin/
```

## Verify installation

```bash
ansible --version
ansible-playbook --version
ansible-galaxy --version
```

---

# 6. Install Semaphore UI

Semaphore UI provides a graphical management interface for Ansible.

**Target operating system:** Ubuntu 24.04.

## Step 1: Make the script executable

```bash
chmod +x install-semaphore.sh
```

## Step 2: Install using default settings

```bash
sudo ./install-semaphore.sh
```

Default configuration:

| Setting | Default |
|---|---|
| Semaphore version | Latest |
| HTTP port | 3000 |
| Database | MariaDB |
| Database name | semaphore |
| Database user | semaphore |
| Service user | semaphore |
| Application binary | /usr/local/bin/semaphore |
| Application directory | /var/lib/semaphore |
| Environment file | /etc/semaphore.env |

## Step 3: Install a specific version

```bash
sudo ./install-semaphore.sh --version 2.20.23
```

## Step 4: Change the web interface port

```bash
sudo ./install-semaphore.sh --port 3006
```

## Step 5: Specify both version and port

```bash
sudo ./install-semaphore.sh --version 2.20.23 --port 3006
```

You can also use:

```bash
sudo ./install-semaphore.sh -v latest -p 3006
```

## Environment variable configuration

```bash
sudo SEM_VER=2.20.23 SEM_PORT=3006 ./install-semaphore.sh
```

## Help

```bash
sudo ./install-semaphore.sh --help
```

---

# 7. What the Semaphore Installer Configures

The installer automates the following tasks:

1. Checks root privileges and operating system.
2. Validates the selected version and port.
3. Checks system architecture.
4. Waits for other APT operations and attempts to repair interrupted package configuration.
5. Installs required packages.
6. Installs MariaDB if no MySQL/MariaDB server is detected.
7. Creates the Semaphore database and database user.
8. Generates database credentials and application secrets.
9. Downloads the Semaphore binary from GitHub releases.
10. Creates a dedicated Linux service account.
11. Creates the application directory.
12. Generates the environment configuration file.
13. Creates a systemd service.
14. Starts and enables Semaphore.
15. Checks application health.
16. Creates or updates the initial administrator account.

## Database configuration

Default database:

```text
Database: semaphore
Username: semaphore
Host:     127.0.0.1
Port:     3306
Backend:  MariaDB
```

Database credentials are stored in:

```text
/etc/semaphore.env
```

## Application configuration

```text
/etc/semaphore.env
```

Permissions:

```text
root:semaphore
640
```

The installer generates and preserves application secrets on subsequent runs.

## Application directories

```text
/usr/local/bin/semaphore
/var/lib/semaphore
/var/lib/semaphore/tmp
/etc/semaphore.env
/etc/systemd/system/semaphore.service
```

## systemd service

Service name:

```text
semaphore.service
```

Start:

```bash
sudo systemctl start semaphore
```

Stop:

```bash
sudo systemctl stop semaphore
```

Restart:

```bash
sudo systemctl restart semaphore
```

Enable at boot:

```bash
sudo systemctl enable semaphore
```

Check status:

```bash
sudo systemctl status semaphore
```

View logs:

```bash
sudo journalctl -u semaphore -f
```

---

# 8. Access Semaphore UI

After successful installation, open:

```text
http://SERVER-IP:3000
```

If you selected a different port, replace `3000` with that port.

Default administrator login:

```text
Username: admin
Email:    admin@localhost
```

The administrator password is randomly generated during the first installation.

The script prints the generated password and stores it in:

```text
/etc/semaphore.env
```

Retrieve it with:

```bash
sudo grep '^SEMAPHORE_ADMIN_PASSWORD=' /etc/semaphore.env
```

Protect this file. It contains sensitive database and application credentials.

---

# 9. Semaphore UI Initial Configuration

After logging in, configure Semaphore in this order.

## Step 1: Create a project

Create a project for your infrastructure.

Example:

```text
Project: Linux Infrastructure Automation
```

## Step 2: Configure SSH Key

Add the private SSH key used to connect to managed servers.

The corresponding public key must be installed on those servers.

## Step 3: Create Inventory

Example inventory:

```ini
[webservers]
192.168.1.10
192.168.1.11

[databaseservers]
192.168.1.20

[monitoring]
192.168.1.30
```

## Step 4: Add Repository

Connect your Git repository containing Ansible playbooks.

Example:

```text
Repository:
https://github.com/YOUR_USERNAME/ansible-playbooks.git
```

## Step 5: Create Environment

Configure required variables, SSH settings and other execution parameters.

## Step 6: Create Task Template

Create a task template and select:

- Inventory
- Repository
- Playbook
- SSH credentials
- Environment

## Step 7: Execute Automation

Run the task template and review execution output and logs.

---

# 10. Recommended Ansible Project Structure

For a separate playbook repository, use the following structure:

```text
ansible-playbooks/
│
├── ansible.cfg
│
├── inventory/
│   ├── production/
│   │   └── hosts.yml
│   └── development/
│       └── hosts.yml
│
├── playbooks/
│   ├── ping.yml
│   ├── system-update.yml
│   ├── create-users.yml
│   ├── configure-ssh.yml
│   ├── configure-firewall.yml
│   └── install-nginx.yml
│
├── group_vars/
│   ├── all.yml
│   ├── webservers.yml
│   └── databaseservers.yml
│
├── host_vars/
│
├── roles/
│   ├── common/
│   ├── nginx/
│   ├── postgresql/
│   ├── redis/
│   └── monitoring/
│
├── files/
├── templates/
└── README.md
```

---

# 11. Basic Ansible Commands

## Check Ansible version

```bash
ansible --version
```

## Test managed server connectivity

```bash
ansible all -i inventory/production/hosts.yml -m ansible.builtin.ping
```

## Display inventory

```bash
ansible-inventory -i inventory/production/hosts.yml --list
```

## Display inventory groups

```bash
ansible-inventory -i inventory/production/hosts.yml --graph
```

## Execute a playbook

```bash
ansible-playbook -i inventory/production/hosts.yml playbooks/ping.yml
```

## Validate playbook syntax

```bash
ansible-playbook playbooks/ping.yml --syntax-check
```

## Check execution without applying changes

```bash
ansible-playbook playbooks/ping.yml --check
```

---

# 12. Upgrade and Reinstallation

## Ansible

For native package installations, use the appropriate distribution package manager to upgrade Ansible.

For pip-based installations:

```bash
sudo /opt/ansible-venv/bin/pip install --upgrade ansible
```

## Semaphore UI

Run the installer again with the required version:

```bash
sudo ./install-semaphore.sh --version 2.20.23
```

The script reuses the existing database, database password and application secrets.

It updates the binary and restarts the service.

**Important:** If an existing installation uses the Bolt database backend, this script switches it to MariaDB but does not migrate the old Bolt data.

Always back up the database and configuration before upgrading.

---

# 13. Security Recommendations

For production environments:

- Configure HTTPS using Nginx or another reverse proxy.
- Restrict Semaphore access using a firewall or VPN.
- Do not expose the web interface publicly without appropriate protection.
- Protect `/etc/semaphore.env`.
- Use dedicated SSH users with least-privilege permissions.
- Use Ansible Vault for sensitive playbook variables.
- Avoid committing private SSH keys or passwords to GitHub.
- Back up the MariaDB database regularly.
- Review Ansible playbooks before execution.
- Use separate inventories for development and production.
- Keep Ansible and Semaphore updated.

---

# 14. Troubleshooting

## Check Ansible installation

```bash
ansible --version
which ansible
```

## Check Semaphore service

```bash
sudo systemctl status semaphore
```

## View Semaphore logs

```bash
sudo journalctl -u semaphore -n 100
```

## Check listening port

```bash
sudo ss -lntp | grep 3000
```

## Check MariaDB

```bash
sudo systemctl status mariadb
```

## Test local Semaphore API

```bash
curl http://127.0.0.1:3000/api/ping
```

## Check environment configuration

```bash
sudo ls -l /etc/semaphore.env
```

Do not share the complete environment file in public support requests because it contains credentials.

---

# 15. Future Improvements

Possible future additions:

- Ansible installation for additional Linux distributions.
- Automated SSH key deployment.
- Ansible project initialization script.
- Automated inventory generation.
- Ansible Vault setup helper.
- Nginx reverse proxy with HTTPS.
- Automated Semaphore backup and restore.
- Production-ready example playbooks.
- PostgreSQL and Redis automation roles.
- Prometheus monitoring integration.

---

# 16. License and Disclaimer

This repository contains installation and configuration scripts intended to simplify deployment.

Review scripts before running them on production servers. Test changes in a non-production environment first.

Ansible and Semaphore UI are separate open-source projects. Refer to their respective official documentation and licensing terms.

---

# 17. Author and Contributions

Contributions, improvements and bug reports are welcome.

If you find an issue, open a GitHub issue with:

- Operating system and version
- Ansible version
- Semaphore version
- Relevant error messages
- Installation logs (with secrets removed)

---

# 18. GitHub Installation

Clone the repository:

```bash
git clone https://github.com/YOUR_USERNAME/ansible-automation-installer.git
cd ansible-automation-installer
```

Install Ansible:

```bash
sudo bash install_ansible.sh
```

Install Semaphore UI:

```bash
sudo bash install-semaphore.sh
```

**Repository:** `ansible-automation-installer`

**Purpose:** Ansible installation, Semaphore UI deployment and Linux infrastructure automation.
