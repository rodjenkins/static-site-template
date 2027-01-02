# Dev container

One environment for working on a site built from this template: a local web server, the Tailwind CSS compiler, the check tools, Terraform, the AWS CLI and Claude Code. It runs on Apple Silicon (arm64) and on x86_64. The build picks the right binaries and checks each download's sha256 (or, for the AWS CLI, its PGP signature). There is no Node and no nginx.

## What's inside

| Tool | Version | Notes |
|---|---|---|
| Debian | `trixie-20261123-slim` | pinned tag |
| Caddy | 2.11.9 | serves `site/` on port 8080 |
| Tailwind CSS | 4.3.5 | standalone CLI, no Node |
| Terraform | 1.16.5 | |
| AWS CLI | 2.37.13 | v2, aarch64 or x86_64 |
| gitleaks | 8.30.1 | secret scan in `make check` |
| vnu (Nu Html Checker) | 26.12.22 | jar in `/opt/vnu`, run with Debian's `default-jre-headless` |
| lychee | 0.25.0 | link check, run `--offline` |
| Claude Code | 2.1.299 | native install in `~/.local/bin` |

Versions are `ARG`s at the top of the `Dockerfile`, each with its sha256. You run as `dev`, with passwordless `sudo`.

The AWS CLI download is checked against AWS's PGP signature instead, with the AWS CLI Team key in `awscli-public-key.asc` and its fingerprint in `AWSCLI_PGP_FINGERPRINT`. The build fails if the signature doesn't match. The committed key expires on 2027-07-01. To refresh it, replace `awscli-public-key.asc` with the key from the AWS CLI install guide and confirm `gpg --show-keys awscli-public-key.asc` still shows the same fingerprint. If the fingerprint changed, stop and ask Rod.

`AWS_PROFILE` and `AWS_REGION` are not set here. Set them in your own environment for your site's AWS account.

## Open it

**VS Code:** install the Dev Containers extension, open the repo folder, then run **Dev Containers: Reopen in Container**. The first build takes a few minutes, and later opens reuse the image.

**Command line:** `npx @devcontainers/cli up --workspace-folder .`, then `npx @devcontainers/cli exec --workspace-folder . bash`.

Either way you need Docker Desktop (or another Docker engine) running.

## The site starts on its own

On every container start, `postStartCommand` runs `.devcontainer/start-dev.sh`, which:

1. builds `site/assets/css/site.css` from `src/input.css` once,
2. starts the Tailwind watcher, which rebuilds the CSS when you edit `site/` or `src/`,
3. starts Caddy on http://localhost:8080 (forwarded to your machine), with `404.html` for missing paths.

No make target is needed. Logs are in `/tmp/tailwind-watch.log` and `/tmp/caddy.log`. Running the script again leaves a running watcher or Caddy alone, so it never starts a second copy.

The compiled CSS is a build output and is gitignored.

## What it mounts from your machine

| Host | Container | Mode | Why |
|---|---|---|---|
| `~/.gitconfig` | copied to `~/.gitconfig` on start | read-only source | your git identity, without letting the container edit the host file |
| `~/.aws` | `~/.aws` | read-write | `aws sso login` writes its token cache here |
| `~/.ssh` | `~/.ssh` | read-only | git over SSH |
| Docker volume `static-site-claude-config` | `~/.claude` | read-write | keeps your Claude Code login across rebuilds |

All three host paths have to exist, or the container won't start. If one is missing, create it first (for example `touch ~/.gitconfig`).

`~/.ssh` is read-only, so SSH inside the container records new host keys in `~/.ssh-local/known_hosts`, and still trusts every key already in your `~/.ssh/known_hosts`.

## Use it

```bash
make           # list targets
make css       # build the CSS once (minified)
make check     # CSS, then vnu, lychee --offline, gitleaks (tree and history), tfvars guard
claude         # first run asks you to log in
```
