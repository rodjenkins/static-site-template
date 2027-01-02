# Dev environment for a static site built from rodjenkins/static-site-template:
# Caddy, the Tailwind CSS v4 standalone CLI, Terraform, AWS CLI, the check
# tools (vnu, lychee, gitleaks) and Claude Code. Builds on arm64 (Apple
# Silicon) and amd64. No Node, no nginx.

FROM debian:trixie-20261123-slim

ARG TERRAFORM_VERSION=1.16.5
ARG AWSCLI_VERSION=2.37.13
ARG AWSCLI_PGP_FINGERPRINT=FB5DB77FD5C118B80511ADA8A6310ACC4672475C
ARG CADDY_VERSION=2.11.9
ARG CADDY_SHA256_AMD64=5b8cb7faf8726a2028ad96a66e54e6e81e8f361bc6175e5d22bbd997cc5177fb
ARG CADDY_SHA256_ARM64=5e377cff994fc9362a6fcf695c53f226cfca3a3ef85bd3a3687cf252d6310165
ARG TAILWIND_VERSION=4.3.5
ARG TAILWIND_SHA256_AMD64=e47695cee3f0d90623a91f3939b08bdee610eb5ad99340adff9d4145b284d6cc
ARG TAILWIND_SHA256_ARM64=ffcd0d21dbd7c605dc12743ff0c0b47debc963c86b399674084c1c8f2c96ecad
ARG GITLEAKS_VERSION=8.30.1
ARG GITLEAKS_SHA256_AMD64=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
ARG GITLEAKS_SHA256_ARM64=e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080
ARG LYCHEE_VERSION=0.25.0
ARG LYCHEE_SHA256_AMD64=740b9737c542a8fb3f78e1c56542b72963b510c7183c2af15730d6f050d6481f
ARG LYCHEE_SHA256_ARM64=1efac07014185d7e4b14e7f06348648694ecad6b52dcd0fe2478201773d70d8b
# Nu Html Checker: the versioned jar from the immutable npm registry tarball
# (same file on every architecture; Java runs it).
ARG VNU_VERSION=26.12.22
ARG VNU_SHA256=1350f94d396a5efef624a887a7292737e37eb9b68fcdb4e09fcd32eec4ee984f
ARG CLAUDE_CODE_VERSION=2.1.299

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Base packages: what the tools below and day-to-day git work need.
# default-jre-headless runs vnu; procps gives start-dev.sh pgrep.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash-completion ca-certificates curl default-jre-headless git gpg jq less make \
      openssh-client procps sudo unzip vim-tiny \
 && rm -rf /var/lib/apt/lists/*

# Non-root user with passwordless sudo.
RUN useradd -ms /bin/bash dev \
 && echo "dev ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/dev \
 && chmod 0440 /etc/sudoers.d/dev

# The host's ~/.ssh is mounted read-only, so SSH can't add new host keys
# there. Write them to a container-local file first in the list, and
# still trust everything already in the host's known_hosts.
RUN install -d -m 0700 -o dev -g dev /home/dev/.ssh-local \
 && printf '%s\n' \
      'Host *' \
      '    UserKnownHostsFile ~/.ssh-local/known_hosts ~/.ssh/known_hosts' \
      > /etc/ssh/ssh_config.d/10-devcontainer-known-hosts.conf

WORKDIR /tmp/build

# Terraform: checked against HashiCorp's published SHA256SUMS.
RUN arch="$(dpkg --print-architecture)" \
 && zip="terraform_${TERRAFORM_VERSION}_linux_${arch}.zip" \
 && curl -fsSLO "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/${zip}" \
 && curl -fsSLO "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_SHA256SUMS" \
 && grep " ${zip}\$" "terraform_${TERRAFORM_VERSION}_SHA256SUMS" | sha256sum -c - \
 && unzip -q "${zip}" terraform -d /usr/local/bin \
 && rm -rf /tmp/build/*

# AWS CLI v2, pinned version, arch picked automatically (aarch64 / x86_64).
# Checked against AWS's PGP signature with the AWS CLI Team key committed
# next to this file (from the AWS CLI install guide). The build fails unless
# that exact key signed the zip, so a swapped key file fails too.
COPY awscli-public-key.asc /tmp/build/awscli-public-key.asc
RUN url="https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m)-${AWSCLI_VERSION}.zip" \
 && curl -fsSL -o awscliv2.zip "${url}" \
 && curl -fsSL -o awscliv2.zip.sig "${url}.sig" \
 && GNUPGHOME="$(mktemp -d)" \
 && export GNUPGHOME \
 && gpg --batch --quiet --import awscli-public-key.asc \
 && gpg --batch --status-fd 1 --verify awscliv2.zip.sig awscliv2.zip \
      | grep "^\[GNUPG:\] VALIDSIG ${AWSCLI_PGP_FINGERPRINT} " >/dev/null \
 && rm -rf "${GNUPGHOME}" \
 && unzip -q awscliv2.zip \
 && ./aws/install \
 && rm -rf /tmp/build/*

# Caddy, Tailwind standalone CLI, gitleaks, lychee: sha256-verified per arch.
RUN arch="$(dpkg --print-architecture)" \
 && if [ "$arch" = "arm64" ]; then \
      cd_sha="$CADDY_SHA256_ARM64"; tw_arch=arm64; tw_sha="$TAILWIND_SHA256_ARM64"; \
      gl_arch=arm64; gl_sha="$GITLEAKS_SHA256_ARM64"; ly_arch=aarch64; ly_sha="$LYCHEE_SHA256_ARM64"; \
    else \
      cd_sha="$CADDY_SHA256_AMD64"; tw_arch=x64;   tw_sha="$TAILWIND_SHA256_AMD64"; \
      gl_arch=x64;   gl_sha="$GITLEAKS_SHA256_AMD64"; ly_arch=x86_64;  ly_sha="$LYCHEE_SHA256_AMD64"; \
    fi \
 && curl -fsSL -o caddy.tgz "https://github.com/caddyserver/caddy/releases/download/v${CADDY_VERSION}/caddy_${CADDY_VERSION}_linux_${arch}.tar.gz" \
 && echo "${cd_sha}  caddy.tgz" | sha256sum -c - \
 && tar xzf caddy.tgz -C /usr/local/bin caddy \
 && curl -fsSL -o tailwindcss "https://github.com/tailwindlabs/tailwindcss/releases/download/v${TAILWIND_VERSION}/tailwindcss-linux-${tw_arch}" \
 && echo "${tw_sha}  tailwindcss" | sha256sum -c - \
 && install -m 0755 tailwindcss /usr/local/bin/tailwindcss \
 && curl -fsSL -o gitleaks.tgz "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${gl_arch}.tar.gz" \
 && echo "${gl_sha}  gitleaks.tgz" | sha256sum -c - \
 && tar xzf gitleaks.tgz -C /usr/local/bin gitleaks \
 && curl -fsSL -o lychee.tgz "https://github.com/lycheeverse/lychee/releases/download/lychee-v${LYCHEE_VERSION}/lychee-${ly_arch}-unknown-linux-gnu.tar.gz" \
 && echo "${ly_sha}  lychee.tgz" | sha256sum -c - \
 && tar xzf lychee.tgz --strip-components=1 -C /usr/local/bin "lychee-${ly_arch}-unknown-linux-gnu/lychee" \
 && rm -rf /tmp/build/*

# vnu: jar in /opt/vnu, run through a small wrapper on PATH.
RUN curl -fsSL -o vnu.tgz "https://registry.npmjs.org/vnu-jar/-/vnu-jar-${VNU_VERSION}.tgz" \
 && echo "${VNU_SHA256}  vnu.tgz" | sha256sum -c - \
 && tar xzf vnu.tgz package/build/dist/vnu.jar \
 && install -D -m 0644 package/build/dist/vnu.jar /opt/vnu/vnu.jar \
 && printf '%s\n' '#!/bin/sh' 'exec java -jar /opt/vnu/vnu.jar "$@"' > /usr/local/bin/vnu \
 && chmod 0755 /usr/local/bin/vnu \
 && rm -rf /tmp/build/*

# Locale. The slim image ships no locales; C.UTF-8 is built into glibc.
# Set it as the image default and again for login shells, so a forwarded
# LANG/LC_ALL can't win.
ENV LANG=C.UTF-8 LC_ALL=C.UTF-8
RUN printf '%s\n' 'export LANG=C.UTF-8' 'export LC_ALL=C.UTF-8' > /etc/profile.d/locale.sh

USER dev
WORKDIR /home/dev

# Claude Code CLI (native installer, pinned version) into ~/.local/bin.
RUN curl -fsSL https://claude.ai/install.sh | bash -s "${CLAUDE_CODE_VERSION}" \
 && mkdir -p /home/dev/.claude /home/dev/.aws \
 && printf '%s\n' \
      'export PATH="$HOME/.local/bin:$PATH"' \
      'complete -C /usr/local/bin/aws_completer aws' \
      'complete -C /usr/local/bin/terraform terraform' \
      >> /home/dev/.bashrc
ENV PATH="/home/dev/.local/bin:${PATH}"

WORKDIR /workspace
