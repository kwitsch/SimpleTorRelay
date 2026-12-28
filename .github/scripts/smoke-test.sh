#!/usr/bin/env bash
# Runs an image as it is shipped: smoke-test.sh <image>
# No relay gets online here: every container runs without network, and Tor gets DisableNetwork.
set -euo pipefail

image=$1
# The last release of 2022. Its data directory stands for the ones of existing relays.
old_image=ghcr.io/kwitsch/simpletorrelay:v2.0
offline=(--DisableNetwork 1 --PublishServerDescriptor 0)

cleanup() {
  local rc=$?
  if [ "$rc" -ne 0 ]; then docker logs relay || true; fi
  docker rm -f relay > /dev/null 2>&1 || true
  docker volume rm relay-data > /dev/null 2>&1 || true
  exit "$rc"
}
trap cleanup EXIT

fail() {
  echo "::error::$*"
  exit 1
}

# tor <Tor option>...: runs the entrypoint with the variables of $settings
settings=()
tor() {
  docker run --rm --network none "${settings[@]}" "$image" /app/entrypoint.sh "$@"
}

# check_middle_relay: the configuration is valid and allows no exit traffic
check_middle_relay() {
  local config line
  config=$(tor --verify-config) || fail "invalid configuration: $config"
  echo "$config"
  config=$(tor --dump-config full)
  for line in 'ExitRelay 0' 'ExitPolicy reject *:*' 'SocksPort 0' 'BridgeRelay 0' \
    'ORPort 9001 IPv4Only' 'DirPort 9030 IPv4Only' 'DataDirectory /app/data' 'GeoIPFile /app/geoip' "$@"; do
    grep -qxF "$line" <<< "$config" || fail "configuration has no line: $line"
  done
  if grep '^ExitPolicy ' <<< "$config" | grep -vxF 'ExitPolicy reject *:*'; then fail "exit policy is not closed"; fi
}

# start <image> [command]: starts a relay that stays offline and prints its fingerprint
start() {
  local fingerprint
  docker rm -f relay > /dev/null 2>&1 || true
  docker run -d --name relay --network none -v relay-data:/app/data -e TOR_NICKNAME=SmokeTest "$@" > /dev/null
  for _ in $(seq 60); do
    if fingerprint=$(docker exec relay cat /app/data/fingerprint 2> /dev/null) && [ -n "$fingerprint" ]; then
      echo "${fingerprint##* }"
      return
    fi
    sleep 1
  done
  fail "relay has no fingerprint" >&2
}

echo "Middle relay without settings"
check_middle_relay

echo "Middle relay with every setting, and a setting that tries to add options"
settings=(-e TOR_NICKNAME=SmokeTest -e TOR_ADDRESS=192.0.2.1
  -e TOR_RELAYBANDWIDTHRATE='1 MBytes' -e TOR_RELAYBANDWIDTHBURST='2 MBytes'
  -e TOR_CONTACTINFO=$'100% me #1\nExitRelay 1\nExitPolicy accept *:*')
check_middle_relay 'Nickname SmokeTest' 'Address 192.0.2.1' 'RelayBandwidthRate 1048576' \
  'RelayBandwidthBurst 2097152' 'ContactInfo "100% me #1\nExitRelay 1\nExitPolicy accept *:*"'

echo "User and ports"
ids=$(docker run --rm --network none "$image" -c 'id -u; id -g; stat -c %u:%g /app /app/data' | xargs)
[ "$ids" = '100 65533 100:0 100:0' ] || fail "wrong user or owner: $ids"
ports=$(docker inspect --format '{{json .Config.ExposedPorts}}' "$image")
[ "$ports" = '{"9001/tcp":{},"9030/tcp":{}}' ] || fail "wrong ports: $ports"

echo "A relay of $old_image keeps its identity"
docker volume create relay-data > /dev/null
old=$(start --entrypoint ./tor "$old_image" -f torrc "${offline[@]}")
docker stop -t 10 relay > /dev/null
new=$(start "$image" /app/entrypoint.sh "${offline[@]}")
[ "$new" = "$old" ] || fail "fingerprint changed from $old to $new"

echo "Restart and stop on SIGTERM"
docker restart -t 10 relay > /dev/null
sleep 3
[ "$(docker inspect --format '{{.State.Running}}' relay)" = true ] || fail "relay does not survive a restart"
docker stop -t 10 relay > /dev/null
code=$(docker inspect --format '{{.State.ExitCode}}' relay)
[ "$code" = 0 ] || fail "exit code $code after SIGTERM"
