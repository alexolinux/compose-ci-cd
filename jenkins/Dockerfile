ARG JENKINS_VERSION=slim-jdk25

# Stage 1: Shared multi-arch tools downloader
FROM alpine:3.25 AS tools-downloader

ARG ARCH
ARG TF_VERSION
ARG KUBECTL_VERSION
ARG HELM_VERSION
ARG AWS_CLI_VERSION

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
    unzip -q awscliv2.zip && rm awscliv2.zip

# Stage 2: Final Jenkins Stage
FROM jenkins/jenkins:${JENKINS_VERSION:-slim-jdk25}

USER root

# Install necessary packages and Docker CLI
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        apt-transport-https \
        ca-certificates \
        curl \
        gnupg2 \
        lsb-release \
        unzip \
        jq && \
    mkdir -p /etc/apt/keyrings && \
    curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list && \
    apt-get update && \
    apt-get install -y --no-install-recommends docker-ce-cli && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Copy binaries from shared tools-downloader
COPY --from=tools-downloader /downloads/terraform /usr/local/bin/
COPY --from=tools-downloader /downloads/kubectl /usr/local/bin/
COPY --from=tools-downloader /downloads/helm /usr/local/bin/
COPY --from=tools-downloader /downloads/aws /tmp/aws
RUN /tmp/aws/install && rm -rf /tmp/aws

# Docker socket access is granted dynamically via group_add (${DOCKER_GID}) in docker-compose.yml

# Switch back to Jenkins user
USER jenkins