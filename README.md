# proxmark-autoconnect

A single bash function — `pm` — that auto-discovers and connects to your Proxmark, whether it's a **PM3 RDV4 over Bluetooth**, a **PM5 over BLE**, or a **PM5 on WiFi**. One command, no remembering ports or IPs.

## The problem

If you juggle a Proxmark3 RDV4 (bridged over BT) and a Proxmark5 (BLE and WiFi), connecting means remembering which transport, which port, and — for the PM5 on WiFi — which IP the router handed it today. `pm` just tries them in order and connects to whichever responds.

## Install

Append the function to your shell rc, then reload:

```bash
curl -fsSL https://raw.githubusercontent.com/<your-user>/proxmark-autoconnect/main/pm.sh >> ~/.bashrc
source ~/.bashrc
```

Or paste the contents of `pm.sh` into `~/.bashrc` by hand.

## Usage

```bash
pm                      # auto-connect, drop into the client
pm -c "hw version"      # auto-connect and run a single command
pm -c "lf search"       # same idea, LF search
```

Any argument you pass is forwarded to `proxmark3`.

## How it works

Three-tier discovery, stops at the first device that answers a real handshake:

1. **PM3 RDV4 via BridgePRO** — `tcp:localhost:4321`
2. **PM5 via BridgePRO BLE** — `tcp:localhost:4322`
3. **PM5 via WiFi** — parallel scan of your local /24(s) for port 7777, 32-way concurrent probes

Each candidate gets a fast TCP port check first (1 s), then a real `hw version` handshake (4–10 s) before the client is `exec`'d. The handshake matters — it means a random service listening on 7777 won't trick `pm` into hanging.

Subnet detection reads your `ifconfig` output and keeps only RFC1918 ranges. If `ifconfig` isn't present, it falls back to `192.168.1.0/24`, `192.168.0.0/24`, and `10.0.0.0/24`.

## Requirements

- `bash` (uses `/dev/tcp` and herestrings)
- `proxmark3` client on `PATH` ([Iceman fork](https://github.com/RfidResearchGroup/proxmark3))
- [BridgePRO](https://apps.apple.com/app/bridgepro/id1436476557) if you're bridging PM3 BT or PM5 BLE from an android device
- `ifconfig` (optional, for subnet auto-detection)

## Notes

- A full /24 sweep finishes in ~4 seconds thanks to the parallel probes.
- The `exec` means the `proxmark3` client replaces the shell function in your current shell, so Ctrl-C and `exit` behave exactly as if you'd run the client directly.
- Only scans RFC1918 ranges — no outbound noise, no surprises.
- Tested on macOS and Linux.

## License

MIT — see [LICENSE](LICENSE).
