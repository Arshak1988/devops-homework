# DevOps Course - Homework

All my homework for the DevOps course, one folder per assignment, in the order the lessons ran.

| # | Homework | Status | Live links | Folder |
|---|----------|--------|-----------|--------|
| 01 | Cloudflare Pages + Worker - DevOps course website & API | Done | [Pages site](https://devops-homework.pages.dev) / [Worker API](https://devops-path-api.arshakpaskevichyan.workers.dev) | [`01-cloudflare-pages`](01-cloudflare-pages/) |
| 02 | Virtualization - Ubuntu 24.04 in VirtualBox | Writeup, screenshots pending | - | [`02-virtualization`](02-virtualization/) |
| 03 | Ansible basics - ad-hoc commands and first playbooks | Done | - | [`03-ansible-basics`](03-ansible-basics/) |
| 04 | Docker images - write a Dockerfile, build, push to Docker Hub | Images written, push pending | - | [`04-docker-images`](04-docker-images/) |
| 05 | Ansible roles + Docker intro | In progress | - | [`05-ansible-roles-docker`](05-ansible-roles-docker/) |

---

## Homework 01 - submission

| Item | Answer |
|---|---|
| **Pages link** (deployed from this GitHub repo) | https://devops-homework.pages.dev |
| **Worker link** | https://devops-path-api.arshakpaskevichyan.workers.dev |
| **OS + CPU architecture** | **Windows, AMD64** (Windows 11 Home 64-bit, x64-based processor - Intel Core Ultra 7 155U) |
| **Source code** | [`01-cloudflare-pages/`](01-cloudflare-pages/) |

### Screenshot of the site

![DevOpsPath home page](01-cloudflare-pages/docs/screenshot-home.png)

More screenshots: [topic page](01-cloudflare-pages/docs/screenshot-topic.png) / [3D journey](01-cloudflare-pages/docs/screenshot-journey.png) / [arcade](01-cloudflare-pages/docs/screenshot-play.png)

### Checklist

- [x] **1. Website** - HTML + CSS + JavaScript site for a DevOps course covering Ansible, SSH, Virtualization & VirtualBox, Installing Docker, CI/CD, AWS, Kubernetes, Terraform and Monitoring & Observability (Prometheus, Grafana, Loki, Alloy); JavaScript features include dark/light mode, expandable sections, routing, quizzes, a 3D journey and shader background built with Three.js WebGPU + TSL, and two games
- [x] **2. Cloudflare Pages** - code pushed to GitHub, then deployed via *Workers & Pages -> Create -> Pages -> Import an existing Git repository* (root directory `01-cloudflare-pages`); every push to `main` redeploys automatically; `*.pages.dev` link checked
- [x] **3. Cloudflare Worker** - created via *Workers & Pages -> Create -> Worker*, code replaced with the DevOpsPath API; `*.workers.dev` link checked
- [x] **4. Ready for the virtualization lesson**
  - CPU architecture checked: **AMD64** (System type: *64-bit operating system, x64-based processor*)
  - Ubuntu ISO downloaded: `ubuntu-24.04.5.1-desktop-amd64.iso` - SHA-256 verified against the official `SHA256SUMS`
    (`4da4a0c9035da8e68a59a838674f403f0a54472c78a83b4fb7f78d03588f85a7`)
  - VirtualBox **7.2.22** installed (installer SHA-256 and Oracle digital signature verified)
  - WSL 2 installed, with Ubuntu running

---

## Environment

| Layer | What I use |
|---|---|
| Host | Windows 11 Home, AMD64 (Intel Core Ultra 7 155U, 15.5 GB RAM) |
| Node.js | 24 |
| Virtualization | VirtualBox 7.2.22, WSL 2 (Ubuntu 24.04.5 LTS) |
| Ansible | `ansible` 14.6.0 / `ansible-core` 2.21.6, installed with pipx inside WSL |
| Cloud | AWS CLI 2.43.0, EC2 in eu-north-1 |

Everything from homework 03 onwards runs **inside WSL**, not from PowerShell - Ansible has no
Windows control node.

## Repository layout

```
devops-homework/
|-- README.md                  <- this file
|-- 01-cloudflare-pages/       <- website + Worker
|-- 02-virtualization/         <- Ubuntu in VirtualBox
|-- 03-ansible-basics/         <- ad-hoc commands + playbooks 01-05
|-- 04-docker-images/          <- Dockerfiles, Docker Hub push
`-- 05-ansible-roles-docker/   <- roles, Galaxy, Docker CLI, theory answers
```

## A note on secrets

No keys or passwords are committed. `.gitignore` covers `*.pem`, `*.key`, `.env*` and vault
password files; the SSH key for the EC2 instances lives at `~/.ssh/ansible-lesson.pem` on the
control node and is referenced only by path.
