# 04 - Docker images

Homework from the Dec 1 lesson (virtualization vs containerization, image layers, writing a
Dockerfile): write a Dockerfile for a small app, build it, run it locally, push it to Docker Hub.

## Images in this folder

| Folder | Base image | What it is |
|---|---|---|
| `site/` | `nginx:alpine` | Static site served by nginx - copies `index.html` into `/usr/share/nginx/html/`. |
| `pyapp/` | `python:3.12-slim` | Minimal Python app; `WORKDIR /app`, copies `app.py`, runs it as `CMD`. |
| `tool/` | `alpine:3.20` | Throwaway CLI image; installs `curl` with `--no-cache` so no package index is left in the layer. |

`site/` is the one submitted to Docker Hub.

## Build, run, push

```bash
# 1. build
docker build -t <dockerhub-user>/site:v1 ./site

# 2. run it locally and check it works
docker run -d --name site -p 8080:80 <dockerhub-user>/site:v1
curl localhost:8080
docker ps

# 3. push to Docker Hub
docker login
docker push <dockerhub-user>/site:v1

# 4. clean up
docker stop site && docker rm site
```

Note the port mapping differs per image: the nginx image listens on **80** inside the container
(`-p 8080:80`), while a Node app on 3000 would be `-p 8080:3000`.

## Docker Hub

| Item | Value |
|---|---|
| Repository | _add the https://hub.docker.com/r/... link here_ |
| Tag | `v1` |

## What the Dockerfile instructions do

| Instruction | Meaning |
|---|---|
| `FROM` | The base image every later layer is stacked on. |
| `WORKDIR` | Sets the working directory for the instructions that follow, and creates it if missing. |
| `COPY` | Copies files from the build context into the image as a new layer. |
| `RUN` | Executes a command at **build** time and commits the result as a layer. |
| `CMD` | The default command run at **container start** time; overridable on `docker run`. |

Two things worth remembering from the lesson:

- Each instruction is a cached layer, so put what changes least (base image, dependency install)
  before what changes most (your source), or you invalidate the cache on every build.
- `npm ci` installs exactly what is pinned in `package-lock.json`, which is what you want in a
  Dockerfile and in CI; `npm install` may resolve different versions and rewrite the lock file.

## Screenshots

_Add build / run / `docker images` / Docker Hub screenshots here._
