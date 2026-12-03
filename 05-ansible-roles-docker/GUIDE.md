# Homework #2 — Ansible Roles + Docker: step-by-step

Everything below is meant to be run **from WSL Ubuntu**, not from PowerShell — Ansible has no
Windows control node. Your repo lives at `C:\PicsArt\devops-homework`, which inside WSL is
`/mnt/c/PicsArt/devops-homework`.

> Working on `/mnt/c` is fine for editing, but the SSH key must live on the Linux side — WSL
> cannot give a file on `/mnt/c` the `600` permissions SSH demands.

---

## Step 0 — Prepare the control node

**Checked on `arshak@LAPTOP-BCSB7U3V` (Ubuntu 24.04.5, WSL2) on 2026-12-01 — current state:**

| Thing | State |
|---|---|
| Ansible | ✅ `ansible 14.6.0` / `ansible-core 2.21.6`, installed with **pipx** at `~/.local/bin` |
| `community.mysql` | ✅ already bundled inside the pipx `ansible` package |
| SSH key | ✅ `~/.ssh/ansible-lesson.pem`, mode `400` — correct, nothing to do |
| git | ✅ 2.43.0 |
| AWS CLI | ⚠️ v2.43.0 installed but **no credentials and no region** |
| `create-ec2.sh` | ❌ not on this machine |
| Repo | ✅ visible at `/mnt/c/PicsArt/devops-homework` |
| Previous work | `~/ansible-lesson/` (Homework #1: `ansible.cfg`, `inventory.ini`, `playbooks/01-05`) |

> **Do not run `sudo apt install ansible`.** Ansible is already installed via pipx, and apt's
> version is an older 9.2.0 — installing it would put a second `ansible` on `PATH` and you would
> never be sure which one ran. Just verify:

```bash
ansible --version        # ansible [core 2.21.6], executable /home/arshak/.local/bin/ansible
```

If `ansible: command not found`, your shell is missing `~/.local/bin` on `PATH` — open a new
login shell, or `export PATH="$HOME/.local/bin:$PATH"`.

Create the homework folder in your repo and work there from now on:

```bash
mkdir -p /mnt/c/PicsArt/devops-homework/02-ansible-roles-docker
cd /mnt/c/PicsArt/devops-homework/02-ansible-roles-docker
```

---

## Step 1 — Launch the two EC2 instances

### 1a. Configure AWS first — this is currently a blocker

`aws sts get-caller-identity` fails right now with `NoCredentials`, and `describe-instances` fails
with `NoRegion`. `create-ec2.sh` will not get past its first API call until both are set.

```bash
aws configure
# AWS Access Key ID     : <from the course / your IAM user>
# AWS Secret Access Key : <...>
# Default region name   : eu-north-1      <- Homework #1 ran in Stockholm (13.60.x, 51.21.x)
# Default output format : json

aws sts get-caller-identity     # must print your Account / Arn
```

Enter the keys yourself — I won't type credentials into a terminal for you. `~/.aws/credentials`
is outside the repo, so it cannot be committed by accident.

Check nothing is already running and billing you:

```bash
aws ec2 describe-instances \
  --query 'Reservations[].Instances[?State.Name!=`terminated`].[InstanceId,State.Name,PublicIpAddress]' \
  --output table
```

### 1b. Get `create-ec2.sh` and run it

It is not on this machine — it sits next to `HOMEWORK.md` in the lesson repo, and you only
downloaded the markdown. Clone or download the lesson folder from GitHub first.

```bash
chmod +x create-ec2.sh
cat create-ec2.sh        # read it first: it tells you the AMI, the key name and the login user
./create-ec2.sh
```

Write down the two **public** IPs. Check SSH works before touching Ansible:

```bash
ssh -i ~/.ssh/ansible-lesson.pem ubuntu@<WEB_PUBLIC_IP> hostname
ssh -i ~/.ssh/ansible-lesson.pem ubuntu@<DB_PUBLIC_IP>  hostname
```

> If the AMI is Amazon Linux the user is `ec2-user`, not `ubuntu`, and the package tasks below
> need `ansible.builtin.dnf` instead of `ansible.builtin.apt` (`mariadb105-server`,
> `python3-PyMySQL`). This guide assumes **Ubuntu**.

### `inventory.ini`

Same shape as your Homework #1 inventory, with a `db` group added:

```ini
[web]
web1 ansible_host=<WEB_PUBLIC_IP>

[db]
db1 ansible_host=<DB_PUBLIC_IP>

[all:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/ansible-lesson.pem
ansible_python_interpreter=/usr/bin/python3
```

### `ansible.cfg`

Your Homework #1 `ansible.cfg` plus `roles_path` (needed so the Galaxy role in Step 6 is found):

```ini
[defaults]
inventory = ./inventory.ini
roles_path = ./roles:~/.ansible/roles
host_key_checking = False
callback_result_format = yaml
interpreter_python = auto_silent
```

Verify:

```bash
ansible all -m ping          # expect SUCCESS / "pong" twice
```

---

## Step 2 — Create the two roles with `ansible-galaxy`

```bash
ansible-galaxy role init roles/webserver
ansible-galaxy role init roles/database
```

Put this table in your `README.md` — that is the "one line per folder" the task asks for:

| Folder | What it is for |
|---|---|
| `tasks/` | The role's actual steps; `tasks/main.yml` is the entry point. |
| `handlers/` | Tasks that run only when something `notify`s them, once, at the end of the play. |
| `templates/` | Jinja2 files rendered with your variables before being written to the target. |
| `vars/` | Role variables with high precedence — meant to be fixed, not overridden. |
| `defaults/` | Role variables with the lowest precedence — the knobs a user is expected to override. |
| `files/` | Static files copied to the target as-is, with no templating. |
| `meta/` | Role metadata: author, licence, supported platforms, and dependencies on other roles. |

---

## Step 3 — The `webserver` role

**`roles/webserver/defaults/main.yml`**

```yaml
---
webserver_port: 80
webserver_root: /var/www/html
```

**`roles/webserver/tasks/main.yml`**

```yaml
---
- name: Install nginx
  ansible.builtin.apt:
    name: nginx
    state: present
    update_cache: true

- name: Deploy the nginx site configuration
  ansible.builtin.template:
    src: site.conf.j2
    dest: /etc/nginx/sites-available/default
    owner: root
    group: root
    mode: "0644"
  notify: Restart nginx

- name: Deploy index.html from a template
  ansible.builtin.template:
    src: index.html.j2
    dest: "{{ webserver_root }}/index.html"
    owner: root
    group: root
    mode: "0644"

- name: Make sure nginx is running and enabled at boot
  ansible.builtin.service:
    name: nginx
    state: started
    enabled: true
```

**`roles/webserver/handlers/main.yml`**

```yaml
---
- name: Restart nginx
  ansible.builtin.service:
    name: nginx
    state: restarted
```

The handler name and the string in `notify:` must match **exactly** — that is the most common
reason a handler silently does nothing.

**`roles/webserver/templates/site.conf.j2`**

```nginx
server {
    listen {{ webserver_port }} default_server;
    root {{ webserver_root }};
    index index.html;
    server_name _;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

**`roles/webserver/templates/index.html.j2`**

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>{{ ansible_hostname }}</title>
</head>
<body>
  <h1>Hello from {{ ansible_hostname }}</h1>
  <p>IP address: {{ ansible_default_ipv4.address }}</p>
  <p>OS: {{ ansible_distribution }} {{ ansible_distribution_version }}</p>
</body>
</html>
```

`ansible_default_ipv4.address` is the instance's **private** IP — that is expected on EC2; the
public address is NAT-ed and the machine itself never sees it.

---

## Step 4 — The `database` role

**`roles/database/defaults/main.yml`**

```yaml
---
db_name: appdb
db_user: appuser
```

**`roles/database/vars/main.yml`** — the password lives here, never in the tasks

```yaml
---
db_password: "CHANGE_ME_before_running"
```

**`roles/database/tasks/main.yml`**

```yaml
---
- name: Install MariaDB and the Python MySQL client
  ansible.builtin.apt:
    name:
      - mariadb-server
      - python3-pymysql
    state: present
    update_cache: true

- name: Make sure MariaDB is running and enabled at boot
  ansible.builtin.service:
    name: mariadb
    state: started
    enabled: true

- name: Create the database and the application user
  ansible.builtin.import_tasks: db_setup.yml
```

**`roles/database/tasks/db_setup.yml`** — the "extra tasks in a separate file"

```yaml
---
- name: Create the application database
  community.mysql.mysql_db:
    name: "{{ db_name }}"
    state: present
    login_unix_socket: /run/mysqld/mysqld.sock

- name: Create the application user with full rights on that database
  community.mysql.mysql_user:
    name: "{{ db_user }}"
    password: "{{ db_password }}"
    priv: "{{ db_name }}.*:ALL"
    host: localhost
    state: present
    update_password: on_create
    login_unix_socket: /run/mysqld/mysqld.sock
```

Two details decide whether Step 5 gives you `changed=0`:

- `login_unix_socket` lets you authenticate as MariaDB's `root` over the local socket via `sudo`,
  so you need no MySQL root password at all.
- `update_password: on_create`. The default is `always`, which re-applies the password on every
  run and can keep reporting `changed` forever.

### Bonus — encrypt the password with `ansible-vault`

```bash
ansible-vault encrypt_string 'CHANGE_ME_before_running' --name 'db_password'
```

It prints a block like the one below; replace the plain-text line in
`roles/database/vars/main.yml` with it:

```yaml
---
db_password: !vault |
  $ANSIBLE_VAULT;1.1;AES256
  38396165...
  ...
```

From then on run the playbook with `--ask-vault-pass`.

---

## Step 5 — `site.yaml` and idempotency

**`site.yaml`**

```yaml
---
- name: Configure the web server
  hosts: web
  become: true
  roles:
    - webserver

- name: Configure the database server
  hosts: db
  become: true
  roles:
    - database
```

Run it:

```bash
ansible-playbook site.yaml --ask-vault-pass        # drop the flag if you skipped the vault bonus
```

First run: plenty of `changed=…`, plus a `RUNNING HANDLER [webserver : Restart nginx]` line.

Check the page (port 80 must be open in the security group):

```bash
curl http://<WEB_PUBLIC_IP>
```

Now run it a **second** time — this is the screenshot that matters:

```bash
ansible-playbook site.yaml --ask-vault-pass
```

Expected recap: `ok=N  changed=0  failed=0`, and **no** handler line, because nothing changed.

> **One sentence for the README:** idempotency matters because a playbook describes the desired
> state instead of a list of actions, so it can be re-run any number of times and only touches
> what has actually drifted — which makes it safe to run against production and makes
> `changed=0` a real signal that the servers match the code.

A stray `changed` on the second run is almost always one of: `update_password: always` on
`mysql_user`, a `command`/`shell` task with no `creates:` or `changed_when:`, or a template whose
rendered output contains something time-based.

---

## Step 6 — Ansible Galaxy and Docker on the web server

**`requirements.yml`**

```yaml
---
collections:
  - name: community.mysql

roles:
  - name: geerlingguy.docker
```

```bash
ansible-galaxy install -r requirements.yml
```

One file covers both because `ansible-galaxy install -r` understands the `roles:` and
`collections:` keys together. They land in `~/.ansible/collections` and `~/.ansible/roles`, which
is why `roles_path` in `ansible.cfg` includes `~/.ansible/roles`.

> **Heads-up for your setup:** `community.mysql` is *already* bundled inside the pipx `ansible`
> 14.6.0 package, so the database role would work even without this step — it is not evidence
> that `requirements.yml` worked. Run the install anyway (the task asks for it); it places an
> explicit copy in `~/.ansible/collections`, which takes precedence. `geerlingguy.docker` is
> genuinely missing and does need the install. Verify with:
>
> ```bash
> ansible-galaxy collection list community.mysql
> ansible-galaxy role list
> ```

Append a third play to **`site.yaml`**:

```yaml
- name: Install Docker on the web server
  hosts: web
  become: true
  vars:
    docker_users:
      - ubuntu
  roles:
    - geerlingguy.docker
```

```bash
ansible-playbook site.yaml --ask-vault-pass
```

`docker_users` adds `ubuntu` to the `docker` group so you can run `docker` without `sudo`. Group
membership only takes effect in a **new** login session, so log out and back in before Part 2.

---

## Step 7 — Part 2: Docker by hand on the web server

```bash
ssh -i ~/.ssh/ansible-lesson.pem ubuntu@<WEB_PUBLIC_IP>
```

Run the commands one at a time and screenshot each. What each one does:

| Command | What it does |
|---|---|
| `docker version` | Prints the client **and** server (daemon) versions — proves the CLI can reach `dockerd`. |
| `docker run hello-world` | Pulls a tiny test image and runs it; its message confirms the whole pull → create → start path works. |
| `docker pull nginx` | Downloads the `nginx:latest` image layers into local storage without running anything. |
| `docker images` | Lists the images stored locally, with repository, tag, image ID and size. |
| `docker run -d --name myweb -p 8080:80 nginx` | Starts a container from `nginx` detached (`-d`), names it `myweb`, and maps host port 8080 to container port 80. |
| `docker ps` | Lists the containers running right now, with their port mappings. |
| `curl localhost:8080` | Requests the page through the published port — the nginx welcome HTML proves the mapping works. |
| `docker stop myweb && docker ps -a` | Stops the container with SIGTERM; `ps -a` then shows it as `Exited` — stopped, but still on disk. |
| `docker rm myweb && docker rmi nginx` | Deletes the stopped container, then the image (only possible once no container references it). |

Add a `docker ps -a` right after `hello-world` if you want to show that an exited container still
exists until it is removed.

---

## Step 8 — Part 3: theory

The answers are written out in [ANSWERS.md](ANSWERS.md) — put that file in the homework folder and
drop your Part 2 screenshots into its screenshot section.

---

## Step 9 — Submit, then destroy

**`.gitignore`** in the homework folder:

```gitignore
*.pem
*.key
.vault_pass
vault-password*
*.retry
```

```bash
cd /mnt/c/PicsArt/devops-homework
git add 02-ansible-roles-docker
git status                 # confirm no .pem and no plain-text password are staged
git commit -m "Homework 02: Ansible roles (webserver, database) + Docker intro"
git push
```

Update the table at the top of the repo `README.md` so row 02 points at the new folder, then post
the repo link in the Slack thread.

**Last thing, do not skip it:**

```bash
./create-ec2.sh --destroy
```

---

## Quick checklist

- [ ] 2 EC2 instances up, IPs in `inventory.ini`, `ansible all -m ping` green
- [ ] Both roles created with `ansible-galaxy role init`
- [ ] Folder table in the README
- [ ] nginx installed, templated `index.html` showing hostname + IP, handler restarting nginx
- [ ] MariaDB + database + user, extra tasks via `import_tasks`, password in `vars/`
- [ ] Bonus: password encrypted with `ansible-vault`
- [ ] `site.yaml` second run shows `changed=0`, with a screenshot
- [ ] `requirements.yml` installed, `geerlingguy.docker` applied to `web`
- [ ] All Docker commands run, screenshotted, one line each
- [ ] `ANSWERS.md` committed
- [ ] No `.pem` and no plain-text password in git history
- [ ] Servers destroyed
