FROM docker.io/library/node:22-bookworm-slim AS cli
RUN npm install -g --no-audit --no-fund @openai/codex@0.177.4 && codex --version

FROM quay.io/fedora/fedora-toolbox:44
COPY --from=cli /usr/local/ /opt/node/
ENV PATH="/opt/node/bin:${PATH}"
COPY --chmod=755 host-check /usr/local/bin/host-check
RUN useradd --create-home --uid 1000 dev && git --version && python3 --version && codex --version
USER dev
ENV HOME=/home/dev
WORKDIR /home/dev
CMD ["sleep", "infinity"]
