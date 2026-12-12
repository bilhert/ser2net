# ser2net on Alpine Linux
FROM alpine:3.25

RUN apk add --no-cache ser2net \
    # gensio takes a UUCP lock on the serial port in /var/lock; make sure it exists
    && mkdir -p /run/lock && { [ -e /var/lock ] || ln -s /run/lock /var/lock; }

# Defaults: DSMR 4/5 P1 meter on /dev/p1, shared on TCP port 2001 (see README)
ENV SER2NET_DEVICE=/dev/p1 \
    SER2NET_PORT=2001 \
    SER2NET_BAUD=115200 \
    SER2NET_SERIAL=n81 \
    SER2NET_SERIAL_OPTIONS=local \
    SER2NET_MAX_CONNECTIONS=3 \
    SER2NET_KICKOLDUSER=false \
    SER2NET_CONFIG=false

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

EXPOSE 2001

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
