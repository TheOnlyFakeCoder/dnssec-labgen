#!/usr/bin/env bash
set -euo pipefail

LAB="${1:?uso: lab-ns.sh <ruta-del-laboratorio>}"
MANIFEST="$LAB/lab.conf"
CTRL="$LAB/.control"

cd "$LAB"
mkdir -p "$CTRL"

PIDS=()

cleanup() {
    for pid in "${PIDS[@]:-}"; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true
    rm -f "$CTRL/ready"
}
trap cleanup EXIT INT TERM

names=()
ips=()
zones=()

while IFS='|' read -r name zone ip parent sign denial alg ds bad; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    names+=("$name")
    ips+=("$ip")
    zones+=("$zone")
done <"$MANIFEST"

if [[ "${#names[@]}" -eq 0 ]]; then
    echo "ERROR: $MANIFEST no contiene zonas" >&2
    exit 1
fi

ip link set lo up
for ip in "${ips[@]}" 172.40.0.100 172.40.0.101; do
    ip addr add "$ip/32" dev lo 2>/dev/null || true
done

start_server() {
    local name="$1"
    named -c "$LAB/$name/named.conf" -g >"$LAB/$name/named.log" 2>&1 &
    PIDS+=("$!")
}

for name in "${names[@]}"; do
    start_server "$name"
done
start_server recursive-secure
start_server recursive-insecure

ready=0
for _ in $(seq 1 200); do
    ok=1
    for i in "${!names[@]}"; do
        if [[ -z "$(dig +time=1 +tries=1 @"${ips[$i]}" "${zones[$i]}" SOA +short 2>/dev/null)" ]]; then
            ok=0
            break
        fi
    done
    if [[ "$ok" -eq 1 ]] &&
        [[ -n "$(dig +time=1 +tries=1 @172.40.0.100 chaos txt version.bind +short 2>/dev/null)" ]] &&
        [[ -n "$(dig +time=1 +tries=1 @172.40.0.101 chaos txt version.bind +short 2>/dev/null)" ]]; then
        ready=1
        break
    fi
    sleep 0.2
done

if [[ "$ready" -ne 1 ]]; then
    echo "ERROR: el laboratorio no arranco correctamente" >&2
    for name in "${names[@]}" recursive-secure recursive-insecure; do
        echo "----- $name -----" >&2
        tail -n 20 "$LAB/$name/named.log" >&2 2>/dev/null || true
    done
    exit 1
fi

touch "$CTRL/ready"

while :; do
    if [[ -f "$CTRL/stop" ]]; then
        rm -f "$CTRL/stop"
        break
    fi

    if [[ -f "$CTRL/cmd" ]]; then
        mv "$CTRL/cmd" "$CTRL/cmd.run" 2>/dev/null || { sleep 0.1; continue; }
        bash -c "$(cat "$CTRL/cmd.run")" >"$CTRL/out.tmp" 2>&1 || true
        mv "$CTRL/out.tmp" "$CTRL/out"
        rm -f "$CTRL/cmd.run"
    fi

    sleep 0.1
done
