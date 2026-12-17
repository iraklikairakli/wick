# Renders the README screenshots/GIFs with VHS in a throw-away container:
# a made-up user (alex), made-up clusters (shop-prod / shop-stage), a made-up repo.
# Nothing from the machine that builds it ends up in the images.  Run: tools/demo/make.sh
FROM ghcr.io/charmbracelet/vhs:latest
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
RUN apt-get update && apt-get install -y --no-install-recommends sudo git curl ca-certificates zsh jq \
 && useradd -m -s /usr/bin/zsh alex && echo 'alex ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/alex
COPY --chown=alex:alex . /home/alex/wick
USER alex
WORKDIR /home/alex
RUN cd wick && ./install.sh --no-font --no-gnome --no-codex --lang en </dev/null >/dev/null \
 && sudo rm -rf /var/lib/apt/lists/*
RUN bash wick/tools/demo/scene.sh
ENTRYPOINT ["vhs"]
