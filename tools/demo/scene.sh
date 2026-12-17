#!/usr/bin/env bash
# The made-up world the demos run in (inside the container only).
set -euo pipefail
B=$HOME/.local/bin; mkdir -p "$B" "$HOME/.kube"

# two clusters, stage is current
cat > "$HOME/.kube/config" <<'K'
apiVersion: v1
kind: Config
current-context: shop-stage
contexts:
- name: shop-stage
  context: {cluster: shop-stage, user: alex}
- name: shop-prod
  context: {cluster: shop-prod, user: alex}
K

# a kubectl that answers like a small cluster would
cat > "$B/kubectl" <<'K'
#!/usr/bin/env bash
cfg=${KUBECONFIG:-$HOME/.kube/config}
case "$*" in
  "config use-context "*) sed -i "s/^current-context: .*/current-context: $3/" "$cfg"; echo "Switched to context \"$3\"." ;;
  "get pods"*) printf '%-26s %-7s %-18s %-9s %s\n' NAME READY STATUS RESTARTS AGE \
      api-7f9c6d5b8-x2kqp 1/1 Running 0 3d2h api-7f9c6d5b8-m8zrt 1/1 Running 0 3d2h \
      checkout-5d4f8c7b9-qq1vw 1/1 Running 0 26h worker-6c9b7f4d2-9jx7l 0/1 CrashLoopBackOff 7 14m ;;
  "delete pod "*) echo "pod \"$3\" deleted" ;;
  *) echo "kubectl $*" ;;
esac
K
cat > "$B/kubectx" <<'K'
#!/usr/bin/env bash
sed -i "s/^current-context: .*/current-context: $1/" "${KUBECONFIG:-$HOME/.kube/config}"
printf '\033[32m✔\033[0m Switched to context "\033[1m%s\033[0m".\n' "$1"
K
chmod +x "$B/kubectl" "$B/kubectx"
git config --global core.pager cat

# the AI behind `ai` (the real one is Claude Code; here a canned answer keeps the demo offline)
cat > "$B/claude" <<'K'
#!/usr/bin/env bash
sleep 1.5
case "${*: -1}" in
  *biggest*|*largest*) echo 'du -ah . | sort -rh | head -n 5' ;;
  *port*) echo 'ss -tlnp | grep :8080' ;;
  *) echo 'ls -la' ;;
esac
K
chmod +x "$B/claude"

# a project with some history and local changes
P=$HOME/projects/api; mkdir -p "$P/src" "$P/deploy" "$P/assets"
cd "$P"; git init -q -b main
git config user.name Alex; git config user.email alex@example.com
printf 'create table orders (id int);\n' > src/schema.sql
head -c 2400000 /dev/zero > deploy/image.tar
head -c 640000 /dev/zero > assets/hero.png; head -c 90000 /dev/zero > assets/icon.png
printf '# api\n' > README.md; printf 'build:\n\t@echo ok\n' > Makefile
git add -A && git commit -qm "Initial service"
git checkout -qb feature/checkout
printf 'create table payments (id int);\n' >> src/schema.sql; git commit -qam "Checkout: payments table"
printf -- '-- TODO\n' >> src/schema.sql; printf 'replicas: 3\n' > deploy/values.yaml

# inside Docker starship shows a container badge — not something users see
printf '\n[container]\ndisabled = true\n' >> "$HOME/.config/starship.toml"
