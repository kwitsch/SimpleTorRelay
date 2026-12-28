# syntax=docker/dockerfile:1

# The newest Tor at the time of the release, on purpose.
# hadolint ignore=DL3007
FROM ghcr.io/kwitsch/alpinetor:latest AS tor

FROM alpine:3.25

# User and group ids own the mounted data of existing relays, so they must not change.
RUN apk add --no-cache \
    ca-certificates \
    tzdata && \
    adduser -S -D -H -u 100 -G nogroup -s /sbin/nologin tor && \
    install -d -o tor /app /app/data

WORKDIR /app

COPY --from=tor --chown=100:0 /usr/local/bin/tor /geoip ./
COPY --chown=100:0 src/torrc ./
COPY --chown=100:0 --chmod=755 src/entrypoint.sh ./

VOLUME ["/app/data"]

EXPOSE 9001 9030

USER 100:65533

ENTRYPOINT ["/bin/sh"]
CMD ["/app/entrypoint.sh"]
