# ser2net

A small Docker image for [ser2net](https://github.com/cminyard/ser2net), based on Alpine Linux.

ser2net makes a serial port available over TCP. Only one program can open a serial port, but many
clients can connect to ser2net at the same time. They all receive the same data. A common use is
a smart meter P1 cable (DSMR) read by both Home Assistant and evcc.

Platforms: `linux/amd64`, `linux/arm64`, `linux/arm/v7`.

## Quick start

```sh
docker run -d --name ser2net \
  --device /dev/ttyUSB0:/dev/p1 \
  -p 2001:2001 \
  ghcr.io/bilhert/ser2net:latest
```

Or use the included [docker-compose.yml](docker-compose.yml):

```sh
docker compose up -d
docker logs ser2net
```

Use the stable path of your device from `ls -l /dev/serial/by-id/` instead of `/dev/ttyUSB0`, so
the mapping survives reboots and replugging.

Test it with `nc <host> 2001`. You should see the data from the serial port.

## Configuration

Configure the container with environment variables. When it starts, it builds a ser2net config
from them and prints that config to the log.

| Variable | Default | Description |
|---|---|---|
| `SER2NET_DEVICE` | `/dev/p1` | Serial device inside the container |
| `SER2NET_PORT` | `2001` | TCP port clients connect to |
| `SER2NET_BAUD` | `115200` | Baud rate |
| `SER2NET_SERIAL` | `n81` | Parity (`n`/`e`/`o`), data bits, stop bits |
| `SER2NET_SERIAL_OPTIONS` | `local` | Extra serialdev options, comma separated (empty for none) |
| `SER2NET_MAX_CONNECTIONS` | `3` | Clients that can connect at the same time |
| `SER2NET_KICKOLDUSER` | `false` | `true`: a new client disconnects the oldest one when full |
| `SER2NET_CONFIG` | `false` | `true`: use `/config/ser2net.yaml` and ignore the variables above |

### Your own config file

For several ports or other advanced settings, write your own
[ser2net.yaml](https://github.com/cminyard/ser2net/blob/master/ser2net.yaml.5) and mount its folder:

```yaml
    environment:
      SER2NET_CONFIG: "true"
    volumes:
      - ./config:/config:ro
```

[config/ser2net.yaml](config/ser2net.yaml) is an example to start from.

### Example: DSMR smart meter

| Meter | Settings |
|---|---|
| DSMR 4 and 5 | the defaults (`115200`, `n81`) |
| DSMR 2.2 | `SER2NET_BAUD=9600`, `SER2NET_SERIAL=e71` |

In Home Assistant, add the DSMR integration with connection type **Network**, host `ser2net`
(or the server IP) and port `2001`.

## Tags

| Tag | Description |
|---|---|
| `latest` | Latest build |
| `4.6.4` | ser2net version |
| `4.6.4-alpine3.25` | ser2net and Alpine version |
| `YYYYMMDD` | Build date |

Images are rebuilt automatically when the Alpine base image or the ser2net package is updated.

## Notes

The log line `Unable to start mdns` is harmless.

## License

The files in this repository are released under the [MIT License](LICENSE).
The image contains ser2net and Alpine packages, which keep their own licenses
(ser2net: GPL-2.0 / LGPL-2.1, see the [ser2net project](https://github.com/cminyard/ser2net)).
