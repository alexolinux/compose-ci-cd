ARG CODE_VERSION=bookworm

# Stage 1: Shared multi-arch tools downloader
FROM alpine:3.25 AS tools-downloader

ARG ARCH
ARG TF_VERSION
ARG KUBECTL_VERSION
ARG HELM_VERSION
ARG AWS_CLI_VERSION
ARG GH_VERSION=2.108.0

RUN apk add --no-cache curl unzip tar

WORKDIR /downloads

# Download Tools (normalizes optional leading 'v' prefix)
RUN case "${ARCH}" in \
      amd64) AR="amd64"; K_AR="amd64"; H_AR="amd64"; A_AR="x86_64" ;; \
      arm64) AR="arm64"; K_AR="arm64"; H_AR="arm64"; A_AR="aarch64" ;; \
      *) echo "ERROR: ARCH must be 'amd64' or 'arm64' (got '${ARCH}')" >&2; exit 1 ;; \
    esac && \
    TF="${TF_VERSION#v}" && \
    KCTL="v${KUBECTL_VERSION#v}" && \
    HLM="v${HELM_VERSION#v}" && \
    AWS="${AWS_CLI_VERSION#v}" && \
    GH="${GH_VERSION#v}" && \
    echo ">> Downloading terraform ${TF} (${AR})" && \
    curl -fsSLO "https://releases.hashicorp.com/terraform/${TF}/terraform_${TF}_linux_${AR}.zip" && \
    unzip -q "terraform_${TF}_linux_${AR}.zip" && rm "terraform_${TF}_linux_${AR}.zip" && \
    echo ">> Downloading kubectl ${KCTL} (${K_AR})" && \
    curl -fsSLO "https://dl.k8s.io/release/${KCTL}/bin/linux/${K_AR}/kubectl" && chmod +x kubectl && \
    echo ">> Downloading helm ${HLM} (${H_AR})" && \
    curl -fsSLO "https://get.helm.sh/helm-${HLM}-linux-${H_AR}.tar.gz" && \
    tar -xzf "helm-${HLM}-linux-${H_AR}.tar.gz" && mv "linux-${H_AR}/helm" . && rm "helm-${HLM}-linux-${H_AR}.tar.gz" && \
    echo ">> Downloading awscli ${AWS} (${A_AR})" && \
    curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${A_AR}-${AWS}.zip" -o "awscliv2.zip" && \
    unzip -q awscliv2.zip && rm awscliv2.zip && \
    echo ">> Downloading gh v${GH} (${AR})" && \
    curl -fsSLO "https://github.com/cli/cli/releases/download/v${GH}/gh_${GH}_linux_${AR}.tar.gz" && \
    tar -xzf "gh_${GH}_linux_${AR}.tar.gz" && mv "gh_${GH}_linux_${AR}/bin/gh" . && rm -rf "gh_${GH}_linux_${AR}" "gh_${GH}_linux_${AR}.tar.gz"

# Stage 2: Final Service Stage
FROM codercom/code-server:${CODE_VERSION:-bookworm}

ARG HOST_UID=1000
ARG HOST_GID=1000
ARG CONTAINER_USER=coder

ENV HOME=/home/${CONTAINER_USER} \
    SHELL=/bin/zsh

USER root

# Detect package manager and install dependencies dynamically
RUN if command -v apt-get >/dev/null; then \
      apt-get update && \
      apt-get install -y --no-install-recommends git zsh vim sudo procps util-linux && \
      apt-get clean && rm -rf /var/lib/apt/lists/*; \
    else \
      dnf update -y && \
      dnf install -y git zsh vim-enhanced util-linux procps-ng shadow-utils sudo && \
      dnf clean all && rm -rf /var/cache/dnf; \
    fi

# Add sudo support for CONTAINER_USER
RUN echo "${CONTAINER_USER} ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/${CONTAINER_USER} && \
    chmod 0440 /etc/sudoers.d/${CONTAINER_USER}

# Rename user and group to match CONTAINER_USER and IDs
RUN if [ "${CONTAINER_USER}" != "coder" ]; then \
      usermod -l "${CONTAINER_USER}" -d "/home/${CONTAINER_USER}" -m coder && \
      groupmod -n "${CONTAINER_USER}" coder; \
    fi && \
    if [ "$(id -u "${CONTAINER_USER}")" != "${HOST_UID}" ]; then \
      usermod -u "${HOST_UID}" "${CONTAINER_USER}"; \
    fi && \
    if [ "$(id -g "${CONTAINER_USER}")" != "${HOST_GID}" ]; then \
      groupmod -g "${HOST_GID}" "${CONTAINER_USER}" || \
        echo "WARNING: GID ${HOST_GID} already exists in base image; keeping numeric ownership on files." >&2; \
    fi

# Update fixuid configuration to match CONTAINER_USER
RUN if [ -f /etc/fixuid/config.yml ]; then \
      sed -i "s/user: coder/user: ${CONTAINER_USER}/g" /etc/fixuid/config.yml && \
      sed -i "s/group: coder/group: ${CONTAINER_USER}/g" /etc/fixuid/config.yml && \
      sed -i "s|/home/coder|/home/${CONTAINER_USER}|g" /etc/fixuid/config.yml; \
    fi

# Copy binaries from shared tools-downloader
COPY --from=tools-downloader /downloads/terraform /usr/local/bin/
COPY --from=tools-downloader /downloads/kubectl /usr/local/bin/
COPY --from=tools-downloader /downloads/helm /usr/local/bin/
COPY --from=tools-downloader /downloads/gh /usr/local/bin/
COPY --from=tools-downloader /downloads/aws /tmp/aws
RUN /tmp/aws/install && rm -rf /tmp/aws

# Persistent bootstrap wrapper (seeds missing config without overwriting user edits)
COPY code-server/init-dev.sh /usr/local/bin/init-dev.sh
RUN chmod +x /usr/local/bin/init-dev.sh

# Personal configuration, persistent directories and ZSH Enhancements
RUN mkdir -p \
      /home/${CONTAINER_USER}/.config/code-server \
      /home/${CONTAINER_USER}/.config/git \
      /home/${CONTAINER_USER}/.config/gh \
      /home/${CONTAINER_USER}/.ssh \
      /home/${CONTAINER_USER}/.local/share/code-server/User \
      /home/${CONTAINER_USER}/workspace && \
    chmod 700 /home/${CONTAINER_USER}/.ssh && \
    touch /home/${CONTAINER_USER}/.zshrc && \
    git clone --depth 1 https://github.com/alexolinux/zsh-empowered-productivity.git /tmp/zsh-p && \
    USER=${CONTAINER_USER} HOME=/home/${CONTAINER_USER} /bin/bash /tmp/zsh-p/install.sh && \
    git clone --depth 1 https://github.com/alexolinux/zsh-kube-enhancer.git /tmp/zsh-k && \
    USER=${CONTAINER_USER} HOME=/home/${CONTAINER_USER} /bin/bash /tmp/zsh-k/install.sh && \
    rm -rf /tmp/zsh-* && \
    chsh -s $(command -v zsh) ${CONTAINER_USER} && \
    chown -R ${HOST_UID}:${HOST_GID} /home/${CONTAINER_USER}

USER ${HOST_UID}:${HOST_GID}
WORKDIR /home/${CONTAINER_USER}/workspace
SHELL ["/bin/zsh", "-c"]

RUN cat <<EOF > $HOME/.vimrc
syntax on
set showcmd
set wildmenu
set hlsearch
set incsearch
set nu
set ai
set si
set et
set ts=2
set sw=2
set cursorline
set cursorcolumn
set background=dark
colorscheme industry
EOF

# Idempotent init wrapper -> upstream /usr/bin/entrypoint.sh (fixuid + auth)
ENTRYPOINT ["/usr/local/bin/init-dev.sh"]
CMD ["code-server", "--bind-addr", "0.0.0.0:8080", "."]
