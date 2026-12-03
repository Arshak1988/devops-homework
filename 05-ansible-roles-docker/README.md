# 05 - Ansible roles + Docker intro

Course Homework #2: turn the ad-hoc playbooks from [`03-ansible-basics`](../03-ansible-basics/)
into proper roles, pull a collection and a role from Galaxy, then work through the Docker CLI on
the web server.

**Status: in progress.** The theory is written; the roles still need two EC2 instances to run
against.

## What the assignment asks for

| # | Requirement | Done |
|---|---|---|
| 1 | Two EC2 instances (`web`, `db`) with their IPs in `inventory.ini` | [ ] |
| 2 | Roles created with `ansible-galaxy role init`, folder purposes explained | [ ] |
| 3 | `webserver` role: nginx, Jinja2 `index.html` with hostname + IP, restart via handler | [ ] |
| 4 | `database` role: MariaDB, db + user, extra tasks via `import_tasks`, password in `vars` | [ ] |
| 5 | `site.yaml` run twice, second run `changed=0` | [ ] |
| 6 | `requirements.yml` with `community.mysql` and `geerlingguy.docker`, Docker installed on `web` | [ ] |
| 7 | Part 2: Docker CLI walkthrough with screenshots | [ ] |
| 8 | Part 3: theory answers | [x] [`ANSWERS.md`](ANSWERS.md) |
| Bonus | Password encrypted with `ansible-vault` | [ ] |

## Files

| File | What it is |
|---|---|
| [`ANSWERS.md`](ANSWERS.md) | Part 3 theory: images vs containers, OCI, runtimes, CRI, dockerd vs containerd, the 1.24 dockershim removal, Windows containers on Linux. |
| [`GUIDE.md`](GUIDE.md) | Working notes: the full build order with every file's contents, checked against this machine's actual toolchain. |

## Toolchain on the control node

| Thing | Version |
|---|---|
| OS | WSL2 Ubuntu 24.04.5 LTS |
| Ansible | `ansible` 14.6.0 / `ansible-core` 2.21.6, installed with **pipx** (not apt) |
| `community.mysql` | bundled with the pipx `ansible` package |
| AWS CLI | 2.43.0 |

## Before anything runs

1. `aws configure` - there are currently no credentials and no default region, so
   `create-ec2.sh` cannot reach the EC2 API.
2. Get `create-ec2.sh` from the lesson repo; only `HOMEWORK.md` was downloaded.
3. Do **not** `apt install ansible` - it would shadow the pipx install with an older 9.2.0.

## When the servers are up

```bash
ansible all -m ping
ansible-playbook site.yaml --ask-vault-pass
ansible-playbook site.yaml --ask-vault-pass    # second run: changed=0
```

And when the homework is submitted:

```bash
./create-ec2.sh --destroy
```
