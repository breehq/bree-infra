# shellcheck shell=bash disable=SC2034
# What the appliance and the cloud installs share. Sourced; ROOT is the repo's root.
CACHE="$ROOT/.cache"

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
trap 'die "line $LINENO: $BASH_COMMAND failed (exit $?)"' ERR
need() { for c in "$@"; do command -v "$c" >/dev/null || die "$c not found"; done; }
release() { yq -r "$1" "$ROOT/release.yaml"; }

SUBSTRATE_VERSION="$(release .substrate.version)"
SUBSTRATE_IMAGES="$(release .substrate.images)"
SRC="$CACHE/substrate-$SUBSTRATE_VERSION"
export PATH="$CACHE/bin:$PATH"

case "$(uname -m)" in x86_64) ARCH=amd64 ;; aarch64 | arm64) ARCH=arm64 ;; *) die "unsupported machine $(uname -m)" ;; esac
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"

# Tools release.yaml pins (k3d only when asked for), fetched into .cache/bin and checked against their published checksums.
tools() {
  mkdir -p "$CACHE/bin"
  local v
  v="$(release .tools.k3d)"
  if [ "${1:-}" = k3d ] && { ! [ -x "$CACHE/bin/k3d" ] || ! "$CACHE/bin/k3d" version | grep -q "$v"; }; then
    say "fetch k3d $v"
    curl -sSfL -o "$CACHE/k3d" "https://github.com/k3d-io/k3d/releases/download/$v/k3d-$OS-$ARCH"
    (cd "$CACHE" && curl -sSfL "https://github.com/k3d-io/k3d/releases/download/$v/checksums.txt" |
      awk -v f="_dist/k3d-$OS-$ARCH" '$2 == f {print $1 "  k3d"}' | sha256sum -c - >/dev/null) || die "k3d's checksum doesn't match"
    install -m 0755 "$CACHE/k3d" "$CACHE/bin/k3d" && rm "$CACHE/k3d"
  fi
  v="$(release .tools.helm)"
  if ! [ -x "$CACHE/bin/helm" ] || ! "$CACHE/bin/helm" version --short | grep -q "$v"; then
    say "fetch helm $v"
    curl -sSfL -o "$CACHE/helm.tgz" "https://get.helm.sh/helm-$v-$OS-$ARCH.tar.gz"
    (cd "$CACHE" && curl -sSfL "https://get.helm.sh/helm-$v-$OS-$ARCH.tar.gz.sha256sum" |
      awk '{print $1 "  helm.tgz"}' | sha256sum -c - >/dev/null) || die "helm's checksum doesn't match"
    tar -xzf "$CACHE/helm.tgz" -C "$CACHE/bin" --strip-components=1 "$OS-$ARCH/helm" && rm "$CACHE/helm.tgz"
  fi
  # Substrate's installer, built by bree-substrate; kubectl-ate, from Substrate's release.
  v="$SUBSTRATE_VERSION"
  if [ "$(cat "$CACHE/bin/.ate-setup" 2>/dev/null)" != "$v" ]; then
    say "fetch ate-setup $v"
    local base="https://github.com/breehq/bree-substrate/releases/download/ate-setup-$v"
    curl -sSfL -o "$CACHE/ate-setup" "$base/ate-setup-$OS-$ARCH" || die "can't fetch ate-setup $v"
    (cd "$CACHE" && curl -sSfL "$base/checksums.txt" |
      awk -v f="ate-setup-$OS-$ARCH" '$2 == f {print $1 "  ate-setup"}' | sha256sum -c - >/dev/null) ||
      die "ate-setup's checksum doesn't match"
    install -m 0755 "$CACHE/ate-setup" "$CACHE/bin/ate-setup" && rm "$CACHE/ate-setup"
    echo "$v" > "$CACHE/bin/.ate-setup"
  fi
  if [ "$(cat "$CACHE/bin/.kubectl-ate" 2>/dev/null)" != "$v" ]; then
    say "fetch kubectl-ate $v"
    local base="https://github.com/agent-substrate/substrate/releases/download/$v"
    curl -sSfL -o "$CACHE/kubectl-ate" "$base/kubectl-ate-$OS-$ARCH" || die "can't fetch kubectl-ate $v"
    (cd "$CACHE" && curl -sSfL "$base/kubectl-ate-$OS-$ARCH.sha256" |
      awk '{print $1 "  kubectl-ate"}' | sha256sum -c - >/dev/null) || die "kubectl-ate's checksum doesn't match"
    install -m 0755 "$CACHE/kubectl-ate" "$CACHE/bin/kubectl-ate" && rm "$CACHE/kubectl-ate"
    echo "$v" > "$CACHE/bin/.kubectl-ate"
  fi
}

# Substrate's manifests come from its source at the pinned tag; ate-setup reads them from there.
substrate_source() {
  [ -d "$SRC/.git" ] && return
  say "fetch Substrate $SUBSTRATE_VERSION"
  mkdir -p "$CACHE"
  git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$SUBSTRATE_VERSION" https://github.com/agent-substrate/substrate.git "$SRC"
}

# The install's keys in namespace $NS, made once and kept with the cluster; their files in $1,
# with the signing key's public half in $1/signing.pub.pem.
install_keys() {
  local dir="$1"
  mkdir -p "$dir" && chmod 0700 "$dir"
  secret() { kc -n "$NS" get secret "$1" >/dev/null 2>&1; }
  secret bree-web || kc -n "$NS" create secret generic bree-web \
    --from-literal=SECRET_KEY_BASE="$(openssl rand -base64 64 | tr -d '\n')" \
    --from-literal=RELEASE_COOKIE="$(openssl rand -hex 32)" >/dev/null
  secret bree-install-key || kc -n "$NS" create secret generic bree-install-key \
    --from-literal=key="$(openssl rand -base64 32 | tr -d '\n')" >/dev/null
  if ! secret bree-signing-key; then
    (umask 077 && openssl genpkey -algorithm ed25519 -out "$dir/signing.pem")
    kc -n "$NS" create secret generic bree-signing-key --from-file=key.pem="$dir/signing.pem" >/dev/null
  fi
  if ! secret bree-dist-tls; then
    (umask 077 &&
      openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 \
        -subj "/CN=bree core nodes CA" -keyout "$dir/ca.key" -out "$dir/ca.pem" 2>/dev/null &&
      openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
        -subj "/CN=bree core node" -keyout "$dir/node.key" -out "$dir/node.csr" 2>/dev/null &&
      openssl x509 -req -in "$dir/node.csr" -CA "$dir/ca.pem" -CAkey "$dir/ca.key" -CAcreateserial -days 3650 \
        -extfile <(printf 'extendedKeyUsage=serverAuth,clientAuth\n') -out "$dir/node.pem" 2>/dev/null)
    kc -n "$NS" create secret generic bree-dist-tls \
      --from-file=ca.pem="$dir/ca.pem" --from-file=node.pem="$dir/node.pem" --from-file=node.key="$dir/node.key" >/dev/null
  fi
  kc -n "$NS" get secret bree-signing-key -o jsonpath='{.data.key\.pem}' | base64 -d |
    openssl pkey -pubout > "$dir/signing.pub.pem"
}
