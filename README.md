# SimpleTorRelay

[![Publish](https://github.com/kwitsch/SimpleTorRelay/actions/workflows/publish.yml/badge.svg)](https://github.com/kwitsch/SimpleTorRelay/actions/workflows/publish.yml)

Container image of a preconfigured [Tor](https://www.torproject.org/) middle relay. It passes traffic on inside the Tor network and is never an exit. The Tor binary comes from [AlpineTor](https://github.com/kwitsch/AlpineTor).

Platforms: `linux/amd64`, `linux/arm64`, `linux/arm/v7` and `linux/arm/v6`.

## Quick start

```bash
docker run -d --name relay --restart unless-stopped \
  -p 9001:9001 \
  -v tor-relay:/app/data \
  -e TOR_NICKNAME=ExampleRelay \
  -e TOR_CONTACTINFO=your@mail.address \
  ghcr.io/kwitsch/simpletorrelay
```

`docker logs relay` shows the fingerprint of the relay and whether its ORPort is reachable from outside.

## Data

`/app/data` contains the keys of the relay. **Persist it: whoever loses it loses the identity and the reputation of the relay.**

Tor runs as user `100` with group `65533`. A directory of the host that is mounted there has to belong to user `100`:

```bash
install -d -o 100 -g 65533 -m 700 /tordata
```

## Ports

| Port   | Tor option | Forward in the firewall                                     |
| ------ | ---------- | ----------------------------------------------------------- |
| `9001` | `ORPort`   | yes                                                         |
| `9030` | `DirPort`  | not necessary: relays no longer announce it since Tor 0.4.6 |

Both listen on IPv4 only. The port outside has to be the same as inside, because Tor announces `9001`.

## Configuration

All variables are optional. An empty variable counts as unset. A value that Tor does not accept stops the container at startup with a message in the log.

| Variable                  | Tor option            | Example             |
| ------------------------- | --------------------- | ------------------- |
| `TOR_NICKNAME`            | `Nickname`            | `ExampleRelay`      |
| `TOR_CONTACTINFO`         | `ContactInfo`         | `your@mail.address` |
| `TOR_ADDRESS`             | `Address`             | `192.0.2.1`         |
| `TOR_RELAYBANDWIDTHRATE`  | `RelayBandwidthRate`  | `10 MBytes`         |
| `TOR_RELAYBANDWIDTHBURST` | `RelayBandwidthBurst` | `20 MBytes`         |

The [Tor manual](https://2019.www.torproject.org/docs/tor-manual.html.en) describes the options. Every value is taken literally; only surrounding spaces and double quotes are removed. The variables have priority over `/app/torrc`, which contains the fixed part of the configuration.

To check a configuration without starting the relay:

```bash
docker run --rm -e TOR_NICKNAME=ExampleRelay ghcr.io/kwitsch/simpletorrelay /app/entrypoint.sh --verify-config
```

## Example stack

Deploys the relay in a swarm to a node with the label `tor=true`.

```yaml
version: "3.8"

services:
  relay:
    image: ghcr.io/kwitsch/simpletorrelay
    deploy:
      placement:
        constraints:
          - node.labels.tor == true
    volumes:
      - /etc/localtime:/etc/localtime:ro # time zone of the host
      - /tordata:/app/data # keys and state of the relay
    environment:
      - TOR_NICKNAME=ExampleRelay
      - TOR_CONTACTINFO=your@mail.address
    ports: # host mode keeps the traffic out of the ingress network
      - target: 9001
        published: 9001
        protocol: tcp
        mode: host
```

## Image tags

| Tag         | Content                                                |
| ----------- | ------------------------------------------------------ |
| `v<number>` | release with the git tag of the same name, e.g. `v2.0` |
| `latest`    | most recent release                                    |
| `edge`      | latest state of the branch `development`               |

Each image contains the Tor version that `ghcr.io/kwitsch/alpinetor:latest` had when it was built. A new Tor version therefore needs a new release of this repository.

## Development

```bash
npx --yes bats@1.13.0 tests
docker build --pull -t simpletorrelay .
.github/scripts/smoke-test.sh simpletorrelay
```

[AGENTS.md](AGENTS.md) describes the structure and the rules of the repository.

## License

[GPL-2.0](LICENSE)
