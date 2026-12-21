# wick in a box — try it without touching your machine:
#   docker run -it --rm ghcr.io/iraklikairakli/wick
# any supported Ubuntu: docker build --build-arg UBUNTU=22.04 .
ARG UBUNTU=24.04
FROM ubuntu:${UBUNTU}
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 TERM=xterm-256color
RUN apt-get update \
 && apt-get install -y --no-install-recommends sudo ca-certificates git curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd -m -s /bin/bash alex \
 && echo 'alex ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/alex
USER alex
WORKDIR /home/alex
COPY --chown=alex:alex . /home/alex/wick
# the real installer, packages included (no font / GNOME / Claude / Codex inside a container)
RUN cd wick && ./install.sh --no-font --no-terminal --no-claude --no-codex --lang en \
 && sudo chsh -s /usr/bin/zsh alex && sudo rm -rf /var/lib/apt/lists/*
LABEL org.opencontainers.image.source="https://github.com/iraklikairakli/wick" \
      org.opencontainers.image.description="wick: a fast, themeable zsh setup with an AI command helper, for Linux and macOS" \
      org.opencontainers.image.licenses="MIT"
CMD ["zsh", "-l"]
