#!/usr/bin/env bash
# pm: auto-connect to Proxmark3 RDV4 (BT bridge), Proxmark5 (BLE bridge), or Proxmark5 (WiFi)
#
# Usage: pm [proxmark3 args]
# Install: append the function below to ~/.bashrc, then `source ~/.bashrc`
#
# Discovery order:
#   1. PM3 RDV4 via BridgePRO at tcp:localhost:4321
#   2. PM5 via BridgePRO BLE at tcp:localhost:4322
#   3. PM5 via WiFi on port 7777 (parallel scan of local /24s)

pm() {
    local entry label host port

    # 1. Try BridgePRO paths (localhost, always the same address)
    for entry in \
        "PM3 RDV4 (BT bridge)|localhost|4321" \
        "PM5 (BLE bridge)|localhost|4322"
    do
        IFS='|' read -r label host port <<< "$entry"
        timeout 1 bash -c "</dev/tcp/$host/$port" 2>/dev/null || continue
        if timeout 10 proxmark3 -p "tcp:$host:$port" -c "hw version" >/dev/null 2>&1; then
            echo "→ $label"
            exec proxmark3 -p "tcp:$host:$port" "$@" < /dev/tty
        fi
    done

    # 2. Scan WiFi subnets for PM5 (port 7777) using parallel bash probes
    local pm5_ip subnet subnets prefix

    if command -v ifconfig >/dev/null 2>&1; then
        subnets=$(ifconfig 2>/dev/null | awk '
            /^[a-z]/ { iface = $1; sub(/:$/, "", iface) }
            /inet / && iface !~ /^(lo|rmnet|dummy)/ {
                ip = $2
                if (ip ~ /^(10|192\.168|172\.(1[6-9]|2[0-9]|3[0-1]))\./) {
                    n = split(ip, parts, ".")
                    print parts[1]"."parts[2]"."parts[3]".0/24"
                }
            }' | sort -u)
    fi

    [ -z "$subnets" ] && subnets=$'192.168.1.0/24\n192.168.0.0/24\n10.0.0.0/24'

    while IFS= read -r subnet; do
        [ -z "$subnet" ] && continue
        prefix="${subnet%.0/24}"
        echo "→ scanning $subnet for PM5…"
        pm5_ip=$(
            export PREFIX="$prefix"
            seq 1 254 | xargs -I{} -P 32 sh -c '
                timeout 0.5 bash -c "</dev/tcp/${PREFIX}.{}/7777" 2>/dev/null && echo "${PREFIX}.{}"
            ' 2>/dev/null | head -1
        )
        [ -z "$pm5_ip" ] && continue
        if timeout 4 proxmark3 -p "tcp:$pm5_ip:7777" -c "hw version" >/dev/null 2>&1; then
            echo "→ PM5 (WiFi at $pm5_ip)"
            exec proxmark3 -p "tcp:$pm5_ip:7777" "$@" < /dev/tty
        fi
    done <<< "$subnets"

    echo "✗ No Proxmark reachable. Power one on (or check BridgePRO)." >&2
    return 1
}
