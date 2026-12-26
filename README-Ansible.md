# Ansible quick start

## Folder structure

```
~/ansible-project/
├── install_ansible.sh   # installs Ansible
├── ansible.cfg          # settings
├── inventory.ini        # list of servers
├── site.yml             # playbook (tasks to run)
└── README.md
```

## Files

**ansible.cfg**

```ini
[defaults]
inventory = ./inventory.ini
```

**inventory.ini** (use your own IPs and username)

```ini
[web]
192.168.1.10

[web:vars]
ansible_user=ubuntu
```

**site.yml**

```yaml
- name: Set up web servers
  hosts: web
  become: true
  tasks:
    - name: Install nginx
      ansible.builtin.package:
        name: nginx
        state: present

    - name: Start and enable nginx
      ansible.builtin.service:
        name: nginx
        state: started
        enabled: true
```

## How to run

```bash
cd ~/ansible-project
sudo bash install_ansible.sh          # 1. install (once)
ssh-keygen -t ed25519                 # 2. create SSH key (once)
ssh-copy-id ubuntu@192.168.1.10       # 3. copy key to each server
ansible web -m ping                   # 4. test connection
ansible-playbook site.yml --check -K  # 5. dry run
ansible-playbook site.yml -K          # 6. apply
```

`-K` asks for the sudo password on the server.

On a fresh server, the dry run can report an error at the start step because nginx is not installed yet.
