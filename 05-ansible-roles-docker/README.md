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
| [`create-ec2.sh`](create-ec2.sh) | Launches the `web` and `db` instances, writes `inventory.ini`, and tears everything down again. |
| [`ANSWERS.md`](ANSWERS.md) | Part 3 theory: images vs containers, OCI, runtimes, CRI, dockerd vs containerd, the 1.24 dockershim removal, Windows containers on Linux. |
| [`GUIDE.md`](GUIDE.md) | Working notes: the full build order with every file's contents, checked against this machine's actual toolchain. |

## `create-ec2.sh`

```bash
./create-ec2.sh             # launch web + db, then generate inventory.ini
./create-ec2.sh --status    # what is running right now
./create-ec2.sh --destroy   # terminate everything and delete the security group
```

| Detail | Value |
|---|---|
| Region | `eu-north-1` (override with `AWS_REGION`) |
| Instance type | `t3.micro` (override with `INSTANCE_TYPE`) |
| Image | Latest Ubuntu 24.04 LTS from Canonical, resolved at run time |
| Key pair | `ansible-lesson`, which already exists in the account |
| Security group | `devops-homework-sg` - SSH from your current public IP only, plus 80 and 8080 from anywhere |

Everything it creates is tagged `Project=devops-homework`, and `--destroy` only touches
resources carrying that tag, so it cannot terminate unrelated instances. Re-running the script
is safe: an instance that already exists is left alone rather than duplicated.

SSH is locked to the public IP you had when the group was created. If your IP changes, re-run
the script (it adds the new rule) or use `--open-ssh` to allow `0.0.0.0/0`.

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
