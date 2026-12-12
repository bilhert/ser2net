#!/bin/sh
# Builds the ser2net config from environment variables, then starts ser2net.
# To use your own YAML instead, mount a folder on /config containing ser2net.yaml
# and set SER2NET_CONFIG=true.
set -eu

case "${SER2NET_CONFIG:-false}" in
    true|false) ;;
    *) echo "SER2NET_CONFIG must be true or false" >&2; exit 1;;
esac

if [ "${SER2NET_CONFIG:-false}" = true ]; then
    config=/config/ser2net.yaml
    [ -f "$config" ] || { echo "SER2NET_CONFIG=true but $config not found (mount your config folder on /config)" >&2; exit 1; }
    echo "Using config file $config"
else
    device="${SER2NET_DEVICE:-/dev/p1}"
    port="${SER2NET_PORT:-2001}"
    baud="${SER2NET_BAUD:-115200}"
    serial="${SER2NET_SERIAL:-n81}"                 # parity, data bits, stop bits
    options="${SER2NET_SERIAL_OPTIONS-local}"       # extra serialdev options, comma separated
    maxconn="${SER2NET_MAX_CONNECTIONS:-3}"
    kick="${SER2NET_KICKOLDUSER:-false}"

    for v in "port=$port" "baud=$baud" "max connections=$maxconn"; do
        case "${v#*=}" in ''|*[!0-9]*) echo "Invalid ${v%%=*}: '${v#*=}' (must be a number)" >&2; exit 1;; esac
    done
    case "$kick" in true|false) ;; *) echo "SER2NET_KICKOLDUSER must be true or false" >&2; exit 1;; esac
    [ -e "$device" ] || echo "Warning: $device does not exist (check the devices: mapping)" >&2

    config=/run/ser2net.yaml
    cat > "$config" <<YAML
%YAML 1.1
---
connection: &con1
  accepter: tcp,$port
  enable: on
  connector: serialdev,$device,$baud$serial${options:+,$options}
  options:
    max-connections: $maxconn
    kickolduser: $kick
YAML
    echo "Generated $config:"
    cat "$config"
fi

exec ser2net -d -c "$config" "$@"
