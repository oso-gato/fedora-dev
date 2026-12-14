FROM quay.io/fedora/fedora-toolbox:44@sha256:303f988db9b313c75e51c5440e812f93dc7e9ebe08bfd76d5641080e52bc248b
LABEL io.codex-box.dev="nested-v2"
RUN dnf -y --repo=fedora --repo=updates --setopt='*.gpgcheck=True' \
        --setopt='*.skip_if_unavailable=False' --setopt=install_weak_deps=False \
        install podman distrobox fuse-overlayfs git python3 shadow-utils util-linux-core && \
    dnf clean all && groupadd -g 1000 dev && useradd -m -d /home/dev -u 1000 -g dev dev && \
    rpm --setcaps shadow-utils && getcap /usr/bin/newuidmap | grep -q cap_setuid && \
    getcap /usr/bin/newgidmap | grep -q cap_setgid && \
    printf 'dev:1:999\ndev:1001:64536\n' > /etc/subuid && cp /etc/subuid /etc/subgid && \
    mkdir -p /run/user/1000 /checks/in /checks/out && ! command -v codex
COPY --chmod=0644 containers.conf /etc/containers/containers.conf.d/dev.conf
COPY --chmod=0644 storage.conf /etc/containers/storage.conf
COPY --chmod=0755 host-check shared/codex-box /usr/local/bin/
COPY --chmod=0755 shared/codex-box-build /usr/local/libexec/
COPY --chmod=0644 shared/Containerfile shared/install-codex.sh shared/sessions.py devpts.sh DEV.md /usr/local/share/codex-box/
COPY --chmod=0755 shared/build-tree /usr/local/share/codex-box/
USER dev
ENV HOME=/home/dev USER=dev SHELL=/bin/bash XDG_RUNTIME_DIR=/run/user/1000 CODEX_BOX_ROLE=dev
WORKDIR /home/dev
CMD ["sleep", "infinity"]
