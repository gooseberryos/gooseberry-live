#!/bin/bash
# Build the Gooseberry OS ISO with live-build inside a throwaway KVM
# virtual machine (Debian 13 cloud image): nothing is installed on the
# host. The local Gooseberry, Cocon and Openbox packages (newest in
# ../gooseberry-desktop/dist, ../cocon/dist and
# ../gooseberry-desktop/openbox/dist) go into the image.
#
# Usage: ./build-iso.sh            -> dist/gooseberry-os-VERSION-amd64.iso (+ .sha256)
#
# Environment:
#   WORK=/var/tmp/gooseberry-vm   image cache (shared with gooseberry-tests)
#   MEM=4096 CPUS=4               builder VM size
#   KEEP=1                        leave the builder VM running at the end
#   ISO_TAG=hwtest                name suffix (gooseberry-os-VERSION-hwtest-amd64.iso),
#                                 so a test build keeps the released image
#
# Needs: qemu-system-x86_64, qemu-img, /dev/kvm access, python3, ssh, curl.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
TOP="$(dirname "$HERE")"
WORK="${WORK:-/var/tmp/gooseberry-vm}"
MEM="${MEM:-4096}"
CPUS="${CPUS:-4}"
IMG_URL="https://cloud.debian.org/images/cloud/trixie/latest"
IMG_NAME="debian-13-generic-amd64.qcow2"

GB_DIST="$TOP/gooseberry-desktop/dist"
GB_VER="$(ls -t "$GB_DIST"/gooseberry-settings_*_all.deb 2>/dev/null | head -1 | sed 's/.*gooseberry-settings_\(.*\)_all.deb/\1/')"
COCON_DEB="$(ls -t "$TOP"/cocon/dist/cocon_*_amd64.deb 2>/dev/null | head -1)"
[ -n "$GB_VER" ] && [ -f "$COCON_DEB" ] || { echo "Build the packages first (gooseberry-desktop/build.sh, cocon/make-source.sh)"; exit 2; }
DEBS=("$COCON_DEB")
for p in gooseberry-desktop gooseberry-base gooseberry-archive-keyring gooseberry-settings gooseberry-theme gooseberry-boot gooseberry-welcome; do
  f="$GB_DIST/${p}_${GB_VER}_all.deb"; [ -f "$f" ] || { echo "Missing $f"; exit 2; }; DEBS+=("$f")
done
# Gooseberry's Openbox (gooseberry-desktop/openbox/build.sh) with its libraries
OB_VER="$(ls -t "$TOP"/gooseberry-desktop/openbox/dist/openbox_*_amd64.deb 2>/dev/null | head -1 | sed 's/.*openbox_\(.*\)_amd64.deb/\1/')"
for p in openbox libobrender32v5 libobt2v5; do
  f="$TOP/gooseberry-desktop/openbox/dist/${p}_${OB_VER}_amd64.deb"; [ -f "$f" ] || { echo "Missing $f (run gooseberry-desktop/openbox/build.sh)"; exit 2; }; DEBS+=("$f")
done
VERSION="$GB_VER"

STAMP="$(date +%Y%m%d-%H%M%S)"
RUN="$WORK/iso-$STAMP"
mkdir -p "$RUN/seed" "$HERE/dist"
LOG="$RUN/build.log"
log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
die() { log "ERROR: $*"; cleanup; exit 1; }

KEY="$RUN/id_ed25519"
SSH_PORT=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
PROXY_PORT=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
HTTP_PORT=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0));print(s.getsockname()[1])')
SSH_OPTS=(-i "$KEY" -p "$SSH_PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)
vssh() { ssh "${SSH_OPTS[@]}" builder@127.0.0.1 "$@"; }
wait_for() { local t=$1; shift; local end=$((SECONDS+t)); until "$@" >/dev/null 2>&1; do
  [ $SECONDS -ge $end ] && return 1; sleep 3; done; }

HTTP_PID=""; QEMU_PID=""; PROXY_PID=""
cleanup() {
  [ -n "$HTTP_PID" ] && kill "$HTTP_PID" 2>/dev/null
  [ -n "$PROXY_PID" ] && kill "$PROXY_PID" 2>/dev/null
  if [ -n "$QEMU_PID" ] && [ "${KEEP:-0}" != 1 ]; then
    kill "$QEMU_PID" 2>/dev/null; sleep 2
    rm -f "$RUN/disk.qcow2"     # 5-10 GB once built: the logs stay
  fi
}
trap 'cleanup; exit 130' INT TERM

if [ ! -f "$WORK/$IMG_NAME" ]; then
  log "Downloading $IMG_NAME"
  curl -fL --progress-bar -o "$WORK/$IMG_NAME.part" "$IMG_URL/$IMG_NAME" || die "download failed"
  curl -fsSL -o "$WORK/SHA512SUMS" "$IMG_URL/SHA512SUMS" || die "checksum download failed"
  want="$(awk -v f="$IMG_NAME" '$2==f {print $1}' "$WORK/SHA512SUMS")"
  [ -n "$want" ] && [ "$want" = "$(sha512sum "$WORK/$IMG_NAME.part" | cut -d' ' -f1)" ] || die "checksum mismatch"
  mv "$WORK/$IMG_NAME.part" "$WORK/$IMG_NAME"
fi

qemu-img create -q -f qcow2 -F qcow2 -b "$WORK/$IMG_NAME" "$RUN/disk.qcow2" 40G || die "qemu-img failed"
ssh-keygen -q -t ed25519 -N '' -f "$KEY"
printf 'instance-id: gooseberry-iso-%s\nlocal-hostname: gooseberry-builder\n' "$STAMP" > "$RUN/seed/meta-data"
cat > "$RUN/seed/user-data" <<EOF
#cloud-config
users:
  - name: builder
    shell: /bin/bash
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    ssh_authorized_keys:
      - $(cat "$KEY.pub")
ssh_pwauth: false
package_update: false
EOF
: > "$RUN/seed/vendor-data"
python3 -m http.server "$HTTP_PORT" --bind 127.0.0.1 --directory "$RUN/seed" >"$RUN/http.log" 2>&1 &
HTTP_PID=$!
# package files come through the caching proxy of gooseberry-tests: kept in
# APT_CACHE on the host, so a rebuild downloads only what changed. Used for
# the build only (lb config --apt-http-proxy); live-build does not leave it
# in the image, and iso-test.sh checks that.
APTPROXY="${APTPROXY:-$HERE/../gooseberry-tests/aptproxy.py}"
PROXY_OPT=""; LB_PROXY=""
if [ -f "$APTPROXY" ]; then
  python3 "$APTPROXY" "$PROXY_PORT" "${APT_CACHE:-$WORK/apt-cache}" >"$RUN/aptproxy.log" 2>&1 &
  PROXY_PID=$!
  PROXY_OPT="-o Acquire::http::Proxy=http://10.0.2.2:$PROXY_PORT -o Acquire::https::Proxy=DIRECT"
  LB_PROXY="--apt-http-proxy http://10.0.2.2:$PROXY_PORT"
else
  log "no aptproxy.py at $APTPROXY: packages are downloaded directly"
fi

qemu-system-x86_64 -name gooseberry-iso-builder -enable-kvm -cpu host -m "$MEM" -smp "$CPUS" \
  -drive file="$RUN/disk.qcow2",if=virtio,format=qcow2 \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$SSH_PORT"-:22 \
  -smbios "type=1,serial=ds=nocloud;s=http://10.0.2.2:$HTTP_PORT/" \
  -display none -serial file:"$RUN/serial.log" &
QEMU_PID=$!
log "builder VM started (pid $QEMU_PID)"
wait_for 300 vssh true || die "no ssh after 5 min"
vssh "cloud-init status --wait" >>"$LOG" 2>&1

log "Installing live-build"
vssh "sudo sed -i 's#https://deb.debian.org#http://deb.debian.org#g; s#https://security.debian.org#http://security.debian.org#g' /etc/apt/sources.list.d/*.sources /etc/apt/mirrors/*.list 2>/dev/null; \
  sudo DEBIAN_FRONTEND=noninteractive apt-get $PROXY_OPT update -q && sudo DEBIAN_FRONTEND=noninteractive apt-get $PROXY_OPT install -y -q live-build" >>"$LOG" 2>&1 \
  || die "live-build install failed"

log "Copying the configuration and the packages ($VERSION)"
# boot menu artwork with this version (name and version under the logo)
python3 "$HERE/bootloader-src/make-boot-menu.py" "$VERSION" >>"$LOG" 2>&1 || die "boot menu artwork failed"
tar -C "$HERE" -czf "$RUN/config.tgz" auto config || die "tar failed"
scp "${SSH_OPTS[@]/-p/-P}" "$RUN/config.tgz" "${DEBS[@]}" builder@127.0.0.1:/tmp/ >/dev/null || die "scp failed"
vssh "mkdir -p ~/live && tar -C ~/live -xzf /tmp/config.tgz && cp /tmp/*.deb ~/live/config/packages.chroot/ \
  && sed -i 's/@VERSION@/$VERSION/' ~/live/auto/config \
  && sed -i 's/@VERSION@/$VERSION/g' ~/live/config/includes.chroot/etc/calamares/branding/gooseberry/branding.desc" >>"$LOG" 2>&1 || die "copy failed"

log "Building the ISO (lb build: about 20-40 minutes)"
vssh "cd ~/live && sudo lb config $LB_PROXY >/dev/null && sudo lb build" >"$RUN/lb.log" 2>&1
ISO_REMOTE="$(vssh 'ls ~/live/*.iso 2>/dev/null | head -1')"
if [ -z "$ISO_REMOTE" ]; then
  tail -40 "$RUN/lb.log"
  die "no ISO built (see $RUN/lb.log)"
fi
OUTISO="$HERE/dist/gooseberry-os-$VERSION${ISO_TAG:+-$ISO_TAG}-amd64.iso"
log "Fetching $ISO_REMOTE"
scp "${SSH_OPTS[@]/-p/-P}" "builder@127.0.0.1:$ISO_REMOTE" "$OUTISO" >/dev/null || die "scp of the ISO failed"
vssh "cat ~/live/chroot.packages.install 2>/dev/null || cat ~/live/*.packages 2>/dev/null" > "$HERE/dist/gooseberry-os-$VERSION${ISO_TAG:+-$ISO_TAG}-amd64.packages" 2>/dev/null
(cd "$HERE/dist" && sha256sum "$(basename "$OUTISO")" > "$(basename "$OUTISO").sha256")
log "ISO: $OUTISO ($(du -h "$OUTISO" | cut -f1))"
cleanup
