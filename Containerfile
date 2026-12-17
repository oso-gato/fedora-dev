# Fedora Toolbox 44, pinned by multi-architecture digest.
FROM registry.fedoraproject.org/fedora-toolbox@sha256:d86c2780f71697df03c8e0ebeca1b2e119fbe2e3748042ec1af1fb94bf0a234b
LABEL io.codex-box.dev="nested-v2"
# Rootless image assembly can drop the file capabilities for ID mapping.
# Restore only the two signed RPM entries. A package-wide restore also
# tries to repair unrelated files omitted by minimal image builds.
RUN dnf -y --repo=fedora --repo=updates --setopt='*.gpgcheck=True' \
        --setopt='*.skip_if_unavailable=False' --setopt=install_weak_deps=False \
        install podman catatonit diffutils distrobox fuse-overlayfs git libcap python3 shadow-utils util-linux-core && \
    dnf clean all && groupadd -g 1000 dev && useradd -m -d /home/dev -u 1000 -g dev dev && \
    caps=$(rpm -q --queryformat '[%{FILENAMES} %{FILECAPS}\n]' shadow-utils) && \
    for id in uid gid; do \
        helper=/usr/bin/new${id}map; cap=cap_set${id}=ep; \
        printf '%s\n' "$caps" | grep -Fx "$helper $cap" >/dev/null && \
        setcap "$cap" "$helper" && test "$(getcap "$helper")" = "$helper $cap" || exit 1; \
    done && \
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
# Fedora's container_engine_t domain needs an entrypoint in the image.
# Podman's --init mounts a binary from the host at /run/podman-init.
ENTRYPOINT ["/usr/libexec/catatonit/catatonit", "--"]
CMD ["sleep", "infinity"]
