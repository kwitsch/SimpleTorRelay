#!/bin/sh
# Starts Tor with torrc and the TOR_* variables: entrypoint.sh [Tor options]
# The variables become command line options. Tor takes those literally, so a value cannot
# add another option, and nothing is written that would pile up with every restart.
set -eu

# Removes surrounding spaces and one pair of double quotes, as Tor does for a line of torrc.
value() {
  v=${1#"${1%%[![:space:]]*}"}
  v=${v%"${v##*[![:space:]]}"}
  case $v in
    '"'*'"') v=${v#'"'} v=${v%'"'} ;;
  esac
  printf '%s' "$v"
}

# Options are added in front, so an argument of the script wins.
if [ -n "${TOR_NICKNAME:-}" ]; then
  set -- --Nickname "$(value "$TOR_NICKNAME")" "$@"
fi
if [ -n "${TOR_CONTACTINFO:-}" ]; then
  set -- --ContactInfo "$(value "$TOR_CONTACTINFO")" "$@"
fi
if [ -n "${TOR_RELAYBANDWIDTHRATE:-}" ]; then
  set -- --RelayBandwidthRate "$(value "$TOR_RELAYBANDWIDTHRATE")" "$@"
fi
if [ -n "${TOR_RELAYBANDWIDTHBURST:-}" ]; then
  set -- --RelayBandwidthBurst "$(value "$TOR_RELAYBANDWIDTHBURST")" "$@"
fi
if [ -n "${TOR_ADDRESS:-}" ]; then
  set -- --Address "$(value "$TOR_ADDRESS")" "$@"
fi

exec ./tor -f torrc "$@"
