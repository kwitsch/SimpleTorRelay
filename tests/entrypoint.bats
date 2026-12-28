#!/usr/bin/env bats
# Runs the entrypoint with a stand-in for Tor that prints one argument per line.

bats_require_minimum_version 1.5.0

setup() {
  cd "$BATS_TEST_TMPDIR" || return
  cp "$BATS_TEST_DIRNAME"/../src/{entrypoint.sh,torrc} .
  printf '#!/bin/sh\nprintf "[%%s]\\n" "$@"\n' > tor
  chmod +x tor
  unset "${!TOR_@}"
}

# expect <argument>...: the arguments after "-f torrc"
expect() {
  local expected
  expected=$(printf '[%s]\n' -f torrc "$@")
  [ "$output" = "$expected" ] || { printf 'expected:\n%s\ngot:\n%s\n' "$expected" "$output"; return 1; }
}

@test "starts Tor with torrc only when no variable is set" {
  run -0 sh entrypoint.sh
  expect
}

@test "an empty variable counts as unset" {
  TOR_NICKNAME='' TOR_ADDRESS='' run -0 sh entrypoint.sh
  expect
}

@test "every variable sets its option" {
  TOR_NICKNAME=Name TOR_CONTACTINFO=me@example.com TOR_ADDRESS=192.0.2.1 \
    TOR_RELAYBANDWIDTHRATE='1 MBytes' TOR_RELAYBANDWIDTHBURST='2 MBytes' run -0 sh entrypoint.sh
  expect --Address 192.0.2.1 --RelayBandwidthBurst '2 MBytes' --RelayBandwidthRate '1 MBytes' \
    --ContactInfo me@example.com --Nickname Name
}

@test "special characters of a value stay as they are" {
  # shellcheck disable=SC2016 # nothing in this value may be expanded
  local contact='100% me \n "Relay" $HOME `id` #1 * '\\
  TOR_CONTACTINFO=$contact run -0 sh entrypoint.sh
  expect --ContactInfo "$contact"
}

@test "surrounding quotes and spaces are removed as in torrc" {
  TOR_NICKNAME='"Name"' TOR_RELAYBANDWIDTHRATE=' 1 MBytes ' run -0 sh entrypoint.sh
  expect --RelayBandwidthRate '1 MBytes' --Nickname Name
}

@test "arguments follow the variables" {
  TOR_NICKNAME=Name run -0 sh entrypoint.sh --verify-config
  expect --Nickname Name --verify-config
}

@test "a restart leaves torrc unchanged" {
  TOR_NICKNAME=Name run -0 sh entrypoint.sh
  TOR_NICKNAME=Name run -0 sh entrypoint.sh
  cmp torrc "$BATS_TEST_DIRNAME/../src/torrc"
}

@test "a failure of Tor is the exit code of the entrypoint" {
  printf '#!/bin/sh\nexit 3\n' > tor
  run -3 sh entrypoint.sh
}
