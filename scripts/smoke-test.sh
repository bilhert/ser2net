#!/usr/bin/env bash
# Smoke test for the image: fake serial port -> container -> two TCP clients.
# Usage: scripts/smoke-test.sh <image>    (needs docker and socat on the host)
set -euo pipefail

image="$1"
work=$(mktemp -d)
name="ser2net-smoke-$$"
port=20010
fail=0

cleanup() {
    docker rm -f "$name" >/dev/null 2>&1 || true
    [ -n "${socat_pid:-}" ] && kill "$socat_pid" 2>/dev/null || true
    rm -rf "$work"
}
trap cleanup EXIT

ok()   { echo "PASS: $*"; }
bad()  { echo "FAIL: $*"; fail=1; }

# Fake serial port: $work/tty is the device for the container, $work/meter is the "meter" side.
# A host pty can't be passed with --device (it belongs to the host's /dev/pts), so the test
# mounts /dev/pts and points SER2NET_DEVICE at the pty instead of mapping it to /dev/p1.
socat "pty,raw,echo=0,link=$work/tty" "pty,raw,echo=0,link=$work/meter" &
socat_pid=$!
for _ in $(seq 20); do [ -e "$work/tty" ] && [ -e "$work/meter" ] && break; sleep 0.2; done
tty=$(readlink -f "$work/tty")

wait_port() {
    for _ in $(seq 50); do
        (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null && return 0
        sleep 0.2
    done
    return 1
}

# Starts the container, connects two clients, sends one "telegram", checks both got it.
run_case() {
    local label="$1"; shift
    docker rm -f "$name" >/dev/null 2>&1 || true
    docker run -d --name "$name" -v /dev/pts:/dev/pts --device-cgroup-rule='c 136:* rwm' \
        -e "SER2NET_DEVICE=$tty" -p "127.0.0.1:$port:2001" "$@" "$image" >/dev/null
    if ! wait_port; then
        bad "$label: port not reachable"; docker logs "$name" || true; return
    fi
    local pids=()
    for c in a b; do
        timeout 5 bash -c "exec 3<>/dev/tcp/127.0.0.1/$port; cat <&3" > "$work/$c.out" 2>/dev/null &
        pids+=($!)
    done
    sleep 1
    msg="/SMOKE-$label-$RANDOM"
    printf '%s\r\n!0000\r\n' "$msg" > "$work/meter"
    sleep 2
    if grep -q "$msg" "$work/a.out" && grep -q "$msg" "$work/b.out"; then
        ok "$label: both clients received data"
    else
        bad "$label: clients did not receive data"; docker logs "$name" || true
    fi
    wait "${pids[@]}" 2>/dev/null || true
}

# 1. Defaults from environment variables
run_case env-defaults
docker logs "$name" 2>&1 | grep -q 'accepter: tcp,2001' && ok "env-defaults: config generated" || bad "env-defaults: no generated config in log"

# 2. Own config file (SER2NET_CONFIG=true)
mkdir -p "$work/config"
printf 'connection: &t\n  accepter: tcp,2001\n  enable: on\n  connector: serialdev,%s,9600e71,local\n  options:\n    max-connections: 2\n' "$tty" > "$work/config/ser2net.yaml"
run_case config-file -e SER2NET_CONFIG=true -v "$work/config:/config:ro"
docker logs "$name" 2>&1 | grep -q 'Using config file' && ok "config-file: file used" || bad "config-file: file not used"

# 3. Invalid input must stop the container with an error
for bad_env in SER2NET_PORT=abc SER2NET_CONFIG=yes; do
    if docker run --rm -e "$bad_env" "$image" >/dev/null 2>&1; then
        bad "$bad_env: container did not fail"
    else
        ok "$bad_env: rejected"
    fi
done
if docker run --rm -e SER2NET_CONFIG=true "$image" >/dev/null 2>&1; then
    bad "SER2NET_CONFIG=true without /config: container did not fail"
else
    ok "SER2NET_CONFIG=true without /config: rejected"
fi

[ "$fail" -eq 0 ] && echo "All smoke tests passed." || { echo "Smoke tests failed."; exit 1; }
