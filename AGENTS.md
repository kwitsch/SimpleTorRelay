# Repository instructions

## Language

Keep this repository entirely in English: all text, code, identifiers, comments, log messages, documentation, commit messages, branch names, pull request titles and descriptions, issues, and review comments. This applies even when the conversation with the user is in another language.

## Project

A container image of a Tor middle relay. `README.md` describes every setting.

| Path                | Content                                                                                       |
| ------------------- | --------------------------------------------------------------------------------------------- |
| `Dockerfile`        | copies `/usr/local/bin/tor` and `/geoip` from `ghcr.io/kwitsch/alpinetor:latest` into `/app`  |
| `src/torrc`         | fixed part of the configuration                                                               |
| `src/entrypoint.sh` | turns the `TOR_*` variables into command line options and starts Tor                          |
| `tests/`            | bats tests of the entrypoint                                                                  |
| `.github/scripts/`  | smoke test of the image, used by CI                                                           |

## Commands

```bash
npx --yes bats@1.13.0 tests
shellcheck src/*.sh .github/scripts/*.sh tests/*.bats
actionlint
hadolint Dockerfile
docker build --pull -t simpletorrelay . && .github/scripts/smoke-test.sh simpletorrelay
```

## Behavior to preserve

- The relay is a middle relay: `ExitRelay 0`, `ExitPolicy reject *:*`, no SOCKS port. An exit exposes its operator to legal risk, so no setting may be able to open it. The smoke test checks this.
- `/app/data` holds the identity of existing relays. This path, the user id `100` and the group id `65533` must not change.
- The ports `9001` and `9030`, the `TOR_*` variables, `/bin/sh` as entrypoint and `/app/entrypoint.sh` as command are the public interface.
- The entrypoint writes no files. It runs in the BusyBox shell of Alpine: POSIX `sh` only.
- A new or changed setting is documented in `README.md` in the same change.

## Tests

- **Never start a relay that goes online**, neither locally nor in CI: it would publish itself to the Tor network. Use `--verify-config` or `--dump-config`, or run it with `--DisableNetwork 1 --PublishServerDescriptor 0` and without a network.
- A bug fix starts with a regression test that fails without the fix.
- Logic of the entrypoint is tested with bats and a stand-in for Tor. What only shows with the real Tor or in the image belongs in the smoke test.
- Fix a linter finding instead of silencing it. An exception names its rule and gives the reason.

## CI and releases

- `ci.yml` runs on every pull request and needs no secrets: linters, bats tests, smoke test on `amd64`, build for all platforms. The smoke test creates a relay with the published image `v2.0` and checks that the new image keeps its fingerprint.
- `publish.yml` runs the same checks and then pushes to `ghcr.io/kwitsch/simpletorrelay`: the branch `development` becomes `edge`, a tag such as `v2.1` becomes `v2.1` and `latest`. A push to `main` publishes nothing.
- A release picks up the Tor version of `ghcr.io/kwitsch/alpinetor:latest`. Publish AlpineTor first, then tag a release here.
- Actions are pinned to a commit with the version as a comment; Dependabot updates them and the Alpine version. The versions of `actionlint`, `hadolint` and `bats` in `ci.yml` are raised by hand.

## Commits and pull requests

- Do not commit to `main`. Work on a branch and open a pull request.
- State in the description what was tried and what it showed.
- Do not add a `Co-authored-by:` trailer or a `Generated with` footer.
