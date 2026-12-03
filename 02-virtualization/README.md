# 02 - Virtualization

Ubuntu 24.04 running as a guest in VirtualBox on the Windows host.

## Host

| Item | Value |
|---|---|
| OS | Windows 11 Home, 64-bit |
| CPU | Intel Core Ultra 7 155U |
| CPU architecture | AMD64 (x64-based processor) |
| RAM | 15.5 GB |
| Hypervisor | VirtualBox 7.2.22 (installer SHA-256 and Oracle signature verified) |

## Guest

| Item | Value |
|---|---|
| ISO | `ubuntu-24.04.5.1-desktop-amd64.iso` |
| SHA-256 | `4da4a0c9035da8e68a59a838674f403f0a54472c78a83b4fb7f78d03588f85a7` (verified against the official `SHA256SUMS`) |
| vCPUs | _fill in_ |
| RAM | _fill in_ |
| Disk | _fill in_ |
| Network mode | _fill in (NAT / bridged)_ |

Also on this machine: **WSL 2** with Ubuntu, which is what every later homework actually runs on
(Ansible has no Windows control node).

## Type 1 vs type 2 hypervisor

- **Type 1 (bare metal)** - runs directly on the hardware with no host OS underneath: ESXi,
  Hyper-V, Xen, KVM. Lower overhead, used on servers.
- **Type 2 (hosted)** - runs as an application on top of an ordinary OS: VirtualBox, VMware
  Workstation. Easier to set up, slower, used on desktops. VirtualBox here is type 2.

A VM virtualizes **hardware** and boots its own kernel, which is why a Linux guest can run on a
Windows host. A container shares the host kernel instead - the distinction that explains why a
Windows container cannot run on a Linux host (see
[`05-ansible-roles-docker/ANSWERS.md`](../05-ansible-roles-docker/ANSWERS.md)).

## Screenshots

_Add VM settings and a screenshot of the running desktop here._
