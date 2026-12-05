# Witcher Online — Docker Server

An unofficial Docker wrapper for the **Witcher Online** server mod for
*The Witcher 3: Wild Hunt*.

The mod itself is **not** included in this repository. You must download it
from its official source, place `WitcherServer.jar` in `mod/`, and build the
image locally. The `mod/` directory is gitignored.

---

## Contents

- [What this is](#what-this-is)
- [Requirements](#requirements)
- [Quick start](#quick-start)
- [Networking and firewall](#networking-and-firewall)
- [Configuration](#configuration)
- [Server console](#server-console)
- [Security notes](#security-notes)

---

## What this is

This repository provides:

- A `Dockerfile` that runs the Witcher Online server on Java 21.
- An entrypoint that keeps configuration and ban/whitelist data in `./data`.
- A `docker-compose.yml` using host networking (recommended on Linux).
- A bridge-networking override for Docker Desktop.
- Safe default configuration files.
- No mod files in git.

The image is built from the mod jar you provide. On every container start, the
entrypoint copies the jar from the image into `./data` and starts the server.
This means rebuilding the image with a newer jar updates the server while
preserving your configuration.

This packaging was tested with the v5.0 server jar on Java 21.

### Files in this repository

| Path | Purpose |
| --- | --- |
| `Dockerfile` | Builds the Java 21 server image. |
| `docker/entrypoint.sh` | Prepares `./data`, copies the jar, drops privileges, starts Java. |
| `config/` | Default `server.properties`, ban list, and whitelist used on first start. |
| `docker-compose.yml` | Default Compose setup using host networking. |
| `docker-compose.bridge.yml` | Bridge-networking override for Docker Desktop. |
| `.env.example` | Example `PUID`/`PGID`/`JAVA_OPTS` settings. |
| `mod/` | **Not in git.** Put the mod jar here before building. |
| `data/` | **Not in git.** Generated at runtime; holds live config and lists. |

---

## Requirements

- A Linux host is recommended (a VPS or dedicated machine works well).
- Docker Engine 20.10+ with the Compose plugin (`docker compose`).
- About 300 MB of disk for the image, plus a small amount for data.
- At least 1 GB of RAM available to the container. More is better for larger
  player counts.
- A public IPv4 address and the ability to open/forward **UDP 40000**.
- The Witcher Online mod, downloaded from its official source.

You do **not** need Java installed on the host; Java 21 is inside the image.

---

## Quick start

> The shell commands below are for Linux/macOS. On Windows, use the PowerShell
> equivalents for file operations (`mkdir`, `Copy-Item`, etc.); the Docker
> commands are the same.

### 1. Clone this repository

```bash
git clone https://github.com/YOUR_USERNAME/witcher-online-docker-server.git
cd witcher-online-docker-server
```

### 2. Download the mod

Download the latest Witcher Online server mod from its official Nexus Mods page:

<https://www.nexusmods.com/witcher3/mods/11590>

Extract the downloaded archive. It contains `WitcherServer.jar` along with
`server.properties`, `banned-players.json`, `whitelisted-players.json`, and
`readme.txt`.

Create a `mod/` directory and place the mod files inside it:

```bash
mkdir -p mod
cp /path/to/extracted/WitcherServerMod/ mod/
```

### 3. Build and start

On Linux:

```bash
docker compose up -d --build
```

On Docker Desktop (macOS/Windows), use the bridge override:

```bash
docker compose -f docker-compose.yml -f docker-compose.bridge.yml up -d --build
```

The first build downloads the Java 21 base image and can take a few minutes.

### 4. Check the logs

```bash
docker compose logs -f --tail=100 witcher-online
```

If you used the bridge override, add the same `-f` flags to the `docker compose`
command.

A successful start looks like:

```text
Launching Witcher Online for The Witcher 3: Wild Hunt...
Author: rejuvenate7 - Github: https://github.com/rejuvenate7
[INFO]: Starting Witcher Online server on *:40000
[INFO]: For help, type "help" or "?"
```

Press `Ctrl-C` to stop following the logs. The server keeps running.

### 6. Connect from the game

Install the matching client-side part of the Witcher Online mod, then connect
to:

```text
<your-server-public-ip>:40000
```

The exact client installation steps are on the Nexus Mods page.

### Manual Docker commands (optional)

If you do not want to use Compose, the equivalent commands are:

```bash
# Build the image.
docker build -t witcher-online-server:local .

# Linux: host networking (recommended).
docker run -d \
  --name witcher-online \
  --restart on-failure:5 \
  --init \
  --interactive \
  --network host \
  -e PUID="$(id -u)" \
  -e PGID="$(id -g)" \
  -v "$PWD/data:/app/server" \
  witcher-online-server:local
```

For Docker Desktop / bridge networking, replace `--network host` with:

```bash
-p 40000:40000/udp -p 40001:40001/tcp
```

Useful commands:

```bash
docker logs -f witcher-online      # follow logs
docker attach witcher-online       # open the server console
docker stop witcher-online         # stop the container
```

---

## Networking and firewall

The server uses **UDP** for game traffic. The optional status page uses **TCP**.

| Port | Protocol | Purpose |
| --- | --- | --- |
| `40000` | UDP | Game server (default). |

### Default: host networking (Linux)

`docker-compose.yml` uses `network_mode: host`. This is recommended because:

- The server sees the real client IP addresses. The ban and whitelist features
  are IP-based, and bridge networking can hide every client behind the Docker
  gateway IP.
- There is no Docker NAT overhead for UDP game traffic.
- You do not need to keep port mappings in sync with `server.properties`.

With host networking, open the ports directly in the host firewall / cloud
security group:

```bash
# Example with ufw
sudo ufw allow 40000/udp
```

If the machine is behind a router, forward **UDP 40000** (and optionally TCP
40001) to the host's LAN IP.

### Bridge networking (Docker Desktop / macOS / Windows)

Host networking is not fully supported on all Docker Desktop setups. Use the
bridge override:

```bash
docker compose -f docker-compose.yml -f docker-compose.bridge.yml up -d --build
```

Then open/forward the published ports shown in `docker-compose.bridge.yml`:

- `40000/udp`
- `40001/tcp`

**Warning:** with bridge networking, Docker may present client connections as
coming from the Docker gateway. IP-based bans and the whitelist may then affect
all players or behave unpredictably. Use host networking on a Linux server if
you need reliable per-IP moderation.

### Changing the game port

Edit `./data/server.properties`:

```properties
port=41000
```

Then restart the container:

```bash
docker compose restart witcher-online
```

If you use host networking, update the firewall/forwarding for the new port.
If you use bridge networking, also update the port mapping in
`docker-compose.bridge.yml` so the host port matches the container port.

---

## Configuration

On first start, the entrypoint creates `./data/` and fills it with:

```text
data/
├── WitcherServer.jar          # copied from the image on every start
├── server.properties          # live configuration
├── banned-players.json        # banned IPs
└── whitelisted-players.json   # whitelisted IPs
```

Edit these files on the host. Stop the container before editing the JSON lists
so the running server does not overwrite your changes.

### `server.properties`

```properties
# UDP game port.
port=40000

# Require connecting IPs to be in whitelisted-players.json.
whitelist=false

# Enable the optional HTTP status page.
svgEnabled=false

# TCP port for the status page (only used when svgEnabled=true).
svgPort=40001
```

Boolean values accept `true`/`false`, `yes`/`no`, `on`/`off`, and `1`/`0`.

Restart after changing the file:

```bash
docker compose restart witcher-online
```

### Ban list and whitelist

Both files are JSON arrays of IP address strings:

```json
[
  "203.0.113.10",
  "2001:db8::1"
]
```

The server normalizes entries and strips ports, so use plain IPs. Manage them
at runtime with the [server console](#server-console) instead of editing the
files while the server is running.

Enable the whitelist in `server.properties`:

```properties
whitelist=true
```

or at runtime:

```text
whitelist on
```

The console `whitelist on|off` toggle applies to the running process only. To
make it persist across restarts, set `whitelist=true` in `server.properties`.
IP entries added or removed with the console are saved to
`whitelisted-players.json` immediately.

---

## Server console

The container keeps stdin open so you can attach to the server console:

```bash
docker attach witcher-online
```

Then use commands such as:

```text
help
list
stats
kick <name|ip>
ban <name|ip>
unban <ip>
whitelist on
whitelist off
whitelist <ip>
whitelist remove <ip>
about
stop
```

To detach without stopping the server, press **`Ctrl-p` then `Ctrl-q`**. Do not
press `Ctrl-C`, which sends an interrupt to the server process.

For a graceful in-app shutdown, attach and type `stop`. The container uses
`restart: on-failure:5`, so a clean exit from `stop` is not restarted; crashes
still are. `docker compose stop` stops the container from outside and also
prevents a restart. IP list changes are saved as they are made.

---

## Security notes

- The mod is third-party binary software. Review and trust its source before
  exposing a server to the internet.
- The Java process runs as an unprivileged user (`PUID:PGID`), not root. The
  entrypoint uses root only to fix volume ownership. Do not set `PUID` or
  `PGID` to `0`.
- The status page has no authentication. Keep TCP 40001 closed unless you need
  it.
- Use a firewall or cloud security group. Expose only the ports you need.
- Keep Docker, the base image, and the mod updated.
- Docker access is effectively root-equivalent on the host. Only give it to
  people you trust.
- Do not publish built images containing the mod.

---

## Legal and licensing

- This project is **unofficial** and is not affiliated with CD Projekt Red,
  rejuvenate7, or Nexus Mods.
- The Witcher Online mod, including `WitcherServer.jar`, is **not** included in
  this repository and is **not** covered by this repository's MIT license.
  Download it from the official Nexus Mods page and follow the author's terms.
- The MIT license in [`LICENSE`](LICENSE) covers only the original Docker
  packaging, scripts, configuration defaults, and documentation in this
  repository.
- Built Docker images contain the mod jar. Do not publish or redistribute them.
- *The Witcher* and *The Witcher 3: Wild Hunt* are trademarks of CD Projekt Red.
  This project does not include or distribute any game assets.
