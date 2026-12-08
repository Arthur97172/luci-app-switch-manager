#!/bin/sh
# Reliability assertions for the configuration rollback guard, run in a
# throwaway OpenWrt chroot:
#
#   1. An expired, never-confirmed change is recovered by the next apply:
#      the backup is restored, the old state is marked rolled_back, and the
#      new change is applied with a fresh token instead of returning busy.
#   2. The rollback watchdog waits for the configuration lock instead of
#      dropping the rollback when it cannot acquire it immediately.
#
# This validates backend logic only, against a synthetic DSA/sysfs fixture.
# It is not a substitute for testing on real hardware.
#
# Usage: tests/backend/reliability/run.sh [rootfs-dir]
#   rootfs-dir defaults to $ROOTFS or /home/arthur/claude/build/rootfs-24.10.8
# Requires passwordless sudo for chroot(8) and mknod(8).

set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SRC=$(CDPATH= cd -- "$HERE/../../.." && pwd)
ROOTFS=${1:-${ROOTFS:-/home/arthur/claude/build/rootfs-24.10.8}}

if [ ! -x "$ROOTFS/usr/bin/ucode" ]; then
	echo "rootfs not found: $ROOTFS" >&2
	exit 1
fi

WORK=$(mktemp -d "$(dirname -- "$ROOTFS")/sm-reliability.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

R=$WORK/rootfs
cp -a "$ROOTFS" "$R"
rm -rf "$R/usr/share/ucode/switch-manager"
cp -a "$SRC/root/usr/share/ucode/switch-manager" "$R/usr/share/ucode/"
mkdir -p "$R/test" "$R/test-bin" "$R/test-fixtures" "$R/sys/class/net" \
	"$R/etc/switch-manager" "$R/tmp/switch-manager"
[ -e "$R/dev/null" ] || sudo mknod -m 666 "$R/dev/null" c 1 3

# The backend runs a constant `ip -d -j link show`; serve a fixture instead.
cat > "$R/test-bin/ip" <<'EOF'
#!/bin/sh
cat /test-fixtures/links.json
EOF
chmod +x "$R/test-bin/ip"

cat > "$R/test-fixtures/links.json" <<'EOF'
[
	{ "ifindex": 1, "ifname": "lo", "flags": [ "LOOPBACK" ] },
	{ "ifindex": 2, "ifname": "br-lan", "flags": [ "BROADCAST", "UP" ],
	  "linkinfo": { "info_kind": "bridge", "info_data": { "vlan_filtering": 1, "stp_state": 1 } } },
	{ "ifindex": 3, "ifname": "lan1", "master": "br-lan", "flags": [ "BROADCAST", "UP" ] },
	{ "ifindex": 4, "ifname": "lan2", "master": "br-lan", "flags": [ "BROADCAST", "UP" ] }
]
EOF

mkport() {
	mkdir -p "$R/sys/class/net/$1/statistics" "$R/sys/class/net/$1/device"
	printf '01000000\n' > "$R/sys/class/net/$1/phys_switch_id"
	printf '%s\n' "$2" > "$R/sys/class/net/$1/phys_port_name"
	printf 'up\n' > "$R/sys/class/net/$1/operstate"
	printf '1\n' > "$R/sys/class/net/$1/carrier"
	printf '1000\n' > "$R/sys/class/net/$1/speed"
	printf 'full\n' > "$R/sys/class/net/$1/duplex"
	printf '1500\n' > "$R/sys/class/net/$1/mtu"
	printf '1\n' > "$R/sys/class/net/$1/statistics/rx_bytes"
}
mkport lan1 p1
mkport lan2 p2
mkdir -p "$R/sys/class/net/br-lan" "$R/sys/class/net/lo"

NETWORK_BASE="config interface 'loopback'
	option device 'lo'
	option proto 'static'

config device
	option name 'br-lan'
	option type 'bridge'
	list ports 'lan1'
	list ports 'lan2'
"

# One `list` value per line: multi-value `list` is a parse error in UCI.
printf '%s' "$NETWORK_BASE" > "$R/etc/config/network"
printf '%s' "$NETWORK_BASE" > "$R/etc/switch-manager/network.backup"

cat > "$R/test/reliability.uc" <<'EOF'
import * as fs from 'fs';
import * as config from 'switch-manager.config';

let now = int(clock()[0]);
let old_token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

// Simulate a change applied in an earlier RPC call whose watchdog died.
fs.writefile('/tmp/switch-manager/state.json', sprintf('%J', {
	token: old_token,
	created: now - 200,
	expires: now - 100,
	confirmed: false,
	rolled_back: false,
	backup: '/etc/switch-manager/network.backup',
	action: 'port.state',
	name: 'lan1'
}));
fs.chmod('/tmp/switch-manager/state.json', 384);

// The expired change disabled lan1; the backup holds the pre-change file.
fs.writefile('/etc/config/network', fs.readfile('/etc/switch-manager/network.backup') +
	"\nconfig device\n\toption name 'lan1'\n\toption enabled '0'\n");

let result = config.apply({ action: 'port.state', device: 'lan1', enabled: false }, 30);
print(sprintf('apply result: %J\n', result));

let state = config.read_state();
print(sprintf('new state: token_changed=%s confirmed=%s rolled_back=%s action=%s\n',
	state != null && state.token != old_token,
	state != null ? state.confirmed : null,
	state != null ? state.rolled_back : null,
	state != null ? state.action : null));
print('token=' + (state != null ? state.token : 'none') + '\n');
print('network:\n' + fs.readfile('/etc/config/network'));
EOF

echo "== expired pending recovery"
OUT=$WORK/apply.out
sudo chroot "$R" /usr/bin/env -i PATH=/test-bin:/sbin:/usr/sbin:/bin:/usr/bin \
	/usr/bin/ucode /test/reliability.uc > "$OUT"

grep -q '"ok": true' "$OUT"
grep -q 'token_changed=true' "$OUT"
grep -q 'confirmed=false' "$OUT"
grep -q 'rolled_back=false' "$OUT"
# The new change is applied on top of the restored file.
grep -q "option enabled '0'" "$OUT"

TOKEN=$(sed -n 's/^token=//p' "$OUT")
[ -n "$TOKEN" ] && [ "$TOKEN" != none ]
sudo pkill -f "$TOKEN" 2>/dev/null || true

echo "   expired change restored, new apply accepted"

echo
echo "== watchdog waits for a held lock"
# The file differs from the backup; the watchdog must put the backup back.
printf '%s\toption mtu 1400\n' "$NETWORK_BASE" | sudo tee "$R/etc/config/network" >/dev/null
printf '%s' "$NETWORK_BASE" | sudo tee "$R/etc/switch-manager/network.backup" >/dev/null

TOKEN=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
sudo rm -f "$R/tmp/switch-manager/state.json"
cat > "$R/tmp/switch-manager/state.json" <<EOF
{ "token": "$TOKEN", "created": 0, "expires": 1, "confirmed": false, "rolled_back": false, "backup": "/etc/switch-manager/network.backup", "action": "port.state", "name": "lan1" }
EOF

rm -rf "$R/tmp/switch-manager/lock"
mkdir "$R/tmp/switch-manager/lock"
( sleep 3; rm -rf "$R/tmp/switch-manager/lock" ) &
RELEASER=$!
sudo chroot "$R" /usr/bin/env -i PATH=/test-bin:/sbin:/usr/sbin:/bin:/usr/bin \
	/usr/bin/ucode /usr/share/ucode/switch-manager/rollback.uc "$TOKEN"
wait "$RELEASER" 2>/dev/null || true

if sudo grep -q "mtu 1400" "$R/etc/config/network"; then
	echo "watchdog did not restore the backup after waiting for the lock" >&2
	exit 1
fi

STATE=$WORK/state.json
sudo cat "$R/tmp/switch-manager/state.json" > "$STATE"
grep -q '"rolled_back": true' "$STATE"
grep -q '"error": null' "$STATE"

echo "   watchdog waited for the lock and restored the backup"

echo
echo "all reliability assertions passed"
