# Homework #2 — Answers

## Part 1 — Ansible

### Role folders

| Folder | What it is for |
|---|---|
| `tasks/` | The role's actual steps; `tasks/main.yml` is the entry point. |
| `handlers/` | Tasks that run only when something `notify`s them, once, at the end of the play. |
| `templates/` | Jinja2 files rendered with your variables before being written to the target. |
| `vars/` | Role variables with high precedence — meant to be fixed, not overridden. |
| `defaults/` | Role variables with the lowest precedence — the knobs a user is expected to override. |
| `files/` | Static files copied to the target as-is, with no templating. |
| `meta/` | Role metadata: author, licence, supported platforms, and dependencies on other roles. |

### Idempotency

A playbook describes the **desired state** rather than a list of actions, so re-running it only
touches what has actually drifted. That is why the second run reports `changed=0`, and it is what
makes the playbook safe to run against production at any time: `changed=0` becomes a real signal
that the servers match the code, and any non-zero `changed` is worth investigating.

Second run recap:

```
PLAY RECAP ***************************************************
db1   : ok=6  changed=0  unreachable=0  failed=0  skipped=0
web1  : ok=5  changed=0  unreachable=0  failed=0  skipped=0
```

<!-- screenshot: ./docs/second-run-changed-0.png -->

---

## Part 2 — Docker commands

| Command | What it does |
|---|---|
| `docker version` | Prints the client **and** server (daemon) versions — proves the CLI can reach `dockerd`. |
| `docker run hello-world` | Pulls a tiny test image and runs it; its message confirms the whole pull → create → start path works. |
| `docker pull nginx` | Downloads the `nginx:latest` image layers into local storage without running anything. |
| `docker images` | Lists the images stored locally, with repository, tag, image ID and size. |
| `docker run -d --name myweb -p 8080:80 nginx` | Starts a container from `nginx` detached (`-d`), names it `myweb`, maps host port 8080 to container port 80. |
| `docker ps` | Lists the containers running right now, with their port mappings. |
| `curl localhost:8080` | Requests the page through the published port — the nginx welcome HTML proves the mapping works. |
| `docker stop myweb && docker ps -a` | Stops the container with SIGTERM; `ps -a` then shows it as `Exited` — stopped, but still on disk. |
| `docker rm myweb && docker rmi nginx` | Deletes the stopped container, then the image (only possible once no container references it). |

<!-- screenshots: ./docs/docker-01-version.png … ./docs/docker-09-rm-rmi.png -->

---

## Part 3 — Theory

### 1. What is an image, and what is a container?

An **image** is a read-only, layered package: a stack of filesystem layers plus a config blob
that says which command to run, which environment variables and user to use, which ports are
exposed, and so on. It is a build artefact that sits on disk or in a registry and does nothing
by itself.

A **container** is one instance created from an image: the image's layers mounted read-only, with
a thin writable layer on top, running as an ordinary Linux process that the kernel has isolated
with namespaces (its own PID, mount, network, UTS and IPC views) and limited with cgroups (CPU,
memory, I/O).

The difference is the same as between a program on disk and a process running it, or between a
class and an object. An image is immutable and shareable, so one image can back many containers;
everything a container writes goes into its own writable layer and disappears when the container
is removed, unless it was written to a volume or bind mount.

### 2. What is OCI? What do the image spec and the runtime spec define?

**OCI** is the Open Container Initiative, a Linux Foundation project started in 2015 (largely out
of Docker donating its container format and runtime) to write vendor-neutral standards for
containers, so images and runtimes from different projects interoperate.

- The **image spec** defines what an image *is* on disk and in a registry: the manifest, the
  config JSON (entrypoint, env, user, architecture, layer order), the layer format, and the
  content-addressable digests that tie it all together. It covers the artefact at rest.
- The **runtime spec** defines how to *run* an already-unpacked image — a "filesystem bundle",
  which is a `rootfs` directory plus a `config.json` describing namespaces, cgroups, mounts,
  capabilities, seccomp and the process to start — and the lifecycle operations a runtime must
  support (`create`, `start`, `kill`, `delete`, `state`).

(There is a third one, the **distribution spec**, which standardises the registry HTTP API used
for pushing and pulling.)

The split is what makes the ecosystem work: anything that produces an OCI image can be run by
anything that implements the OCI runtime spec.

### 3. What is a container runtime? High-level vs low-level

A **container runtime** is the software that actually creates and manages containers on a host.

A **low-level runtime** such as `runc` (or `crun`, `kata-runtime`) is the piece that talks to the
kernel. It takes an OCI bundle, sets up namespaces, cgroups, mounts, capabilities and seccomp,
`exec`s the process, and exits. It knows nothing about images, registries or networks.

A **high-level runtime** such as `containerd` or `CRI-O` is the long-running daemon above that.
It pulls images from registries, verifies and unpacks them into snapshots, manages image and
container metadata, storage and networking (through CNI), supervises container lifecycle and
exposes an API — and then calls a low-level runtime through a shim to do the actual process
creation.

So high-level = image and lifecycle management with an API; low-level = one container, one
kernel-level setup, no state.

### 4. What is CRI, and why does Kubernetes need it?

**CRI** (Container Runtime Interface) is the gRPC API the kubelet uses to talk to the container
runtime on each node. It has two services: `RuntimeService` (pod sandboxes, containers, exec,
attach, logs) and `ImageService` (pull, list, remove images).

Kubernetes needs it because without a stable interface every runtime would require its own code
inside the kubelet. CRI turns the runtime into a pluggable component behind a versioned contract:
a node can run containerd, CRI-O, or something more exotic like Kata Containers, and the kubelet
does not change. Runtimes can also then be developed and released on their own schedule, instead
of tracking Kubernetes releases.

### 5. `dockerd` vs `containerd`: who does what?

`dockerd` is the Docker Engine daemon — the user-facing half. It serves the Docker REST API that
the `docker` CLI calls, and it owns the developer features: `docker build` (BuildKit), the Docker
networking model and `docker network`, volumes, `docker compose` support, Swarm mode, the
image-name conventions and the whole UX.

`containerd` is the layer underneath, and nowadays a project in its own right (CNCF). It does the
unglamorous work: pulling and storing images, managing snapshots, and running and supervising
containers. For each container it starts a `containerd-shim`, and the shim invokes `runc` to do
the kernel-level setup.

So the chain is: `docker` CLI → `dockerd` → `containerd` → `containerd-shim` → `runc` → your
process. `dockerd` is a convenience and build layer on top; `containerd` is the actual container
supervisor, which is why Kubernetes can use it directly and skip `dockerd` entirely.

### 6. Why did Kubernetes 1.24 "remove Docker", and why do Docker images still work?

Docker Engine does not speak CRI. To support it, the kubelet shipped an adapter called
**dockershim** that translated CRI calls into Docker API calls. That was extra code the
Kubernetes project had to maintain for one runtime only, and it added a pointless hop
(kubelet → dockershim → dockerd → containerd → runc) when containerd could be called directly.
Dockershim was deprecated in 1.20 and **removed in 1.24** — so what was removed was the shim, not
container support.

Docker images keep working because an image built by Docker is an OCI image (or the older Docker
v2 format, which containerd also reads). The image format and the runtime are separate concerns:
`docker build` still produces a standard artefact, and containerd or CRI-O on the node runs it
without Docker being installed anywhere. In practice the node's runtime changed; nobody's
Dockerfiles did.

### 7. Bonus — can you run a Windows container on a Linux host?

No, not natively. Containers are not virtual machines: they share the host kernel. A Windows
container's processes are Windows binaries that make Windows syscalls and need Windows system
DLLs and the Windows kernel's own isolation primitives (job objects, silos) — a Linux kernel
cannot provide any of that.

The only way is to stop sharing the kernel: run a Windows VM on the Linux host (or a Hyper-V
isolated Windows host) and run the container there. The reverse direction looks like it works on
Windows only because Docker Desktop quietly runs a Linux VM via WSL 2, so those Linux containers
are on a Linux kernel after all.

For the same reason a Windows container image is also tied to the host build it was made for:
process-isolated Windows containers need the container's Windows version to match the host's
fairly closely, and Hyper-V isolation is what relaxes that.
