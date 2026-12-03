# 03 - Ansible basics

Ad-hoc commands and the first playbooks, run against two EC2 instances from the Ansible lesson.

## Layout

```
03-ansible-basics/
|-- ansible.cfg        <- inventory path, host key checking off, yaml output
|-- inventory.ini      <- the two web servers
|-- files/
|   `-- index.html     <- page deployed by 02-nginx-install.yml
`-- playbooks/
    |-- 01-ping.yml
    |-- 02-nginx-install.yml
    |-- 03-nginx-update.yml
    |-- 04-nginx-remove.yml
    `-- 05-my-tools.yml
```

## Playbooks

| Playbook | What it does |
|---|---|
| `01-ping.yml` | Reaches every host with `ansible.builtin.ping`, runs `uptime` and prints it. `gather_facts: false` and `changed_when: false` keep it a pure read. |
| `02-nginx-install.yml` | Installs nginx, starts and enables it, copies `files/index.html` to `/var/www/html/`. |
| `03-nginx-update.yml` | Upgrades nginx to `state: latest` and restarts it through a **handler**, so the restart happens only when the upgrade actually changed something. |
| `04-nginx-remove.yml` | Stops and disables nginx, then purges it with `autoremove`. `failed_when: false` on the stop lets the playbook run even when the service is already gone. |
| `05-my-tools.yml` | Installs `git`, `curl`, `htop` and creates a `deploy` user with a home directory and a shell. |

## Ad-hoc commands used in the lesson

```bash
ansible web -m ping
ansible web -m apt -a "name=nginx state=present update_cache=yes" -b
ansible web -m service -a "name=nginx state=started enabled=yes" -b
ansible web -m copy -a "src=files/index.html dest=/var/www/html/index.html mode=0644" -b
ansible web -a "curl -s localhost"
```

## Running them

```bash
ansible-playbook playbooks/01-ping.yml
ansible-playbook playbooks/02-nginx-install.yml --check --diff   # dry run first
ansible-playbook playbooks/02-nginx-install.yml
```

## Notes

- The IPs in `inventory.ini` belong to instances that have since been terminated; they are kept
  as a record of the lesson. Replace them before re-running anything.
- The private key is **not** in this repo. `inventory.ini` points at `~/.ssh/ansible-lesson.pem`
  on the control node, and `*.pem` is in `.gitignore`.
- Control node for all of this: WSL2 Ubuntu 24.04, `ansible-core` 2.21.6 installed with pipx.
