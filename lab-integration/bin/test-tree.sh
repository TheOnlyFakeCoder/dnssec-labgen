#!/usr/bin/env bash
set -uo pipefail

LAB="${1:?uso: test-tree.sh <ruta-del-laboratorio>}"
MANIFEST="$LAB/lab.conf"
SEC=172.40.0.100
PLAIN=172.40.0.101

cd "$LAB"

declare -A ZONE IP SIGN PARENT DENIAL ALG
names=()

while IFS='|' read -r name zone ip parent sign denial alg ds bad; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    names+=("$name")
    ZONE["$name"]="$zone"
    IP["$name"]="$ip"
    SIGN["$name"]="$sign"
    PARENT["$name"]="$parent"
    DENIAL["$name"]="$denial"
    ALG["$name"]="$alg"
done <"$MANIFEST"

echo "################ ARBOL ################"
for name in "${names[@]}"; do
    if [[ "${SIGN[$name]}" == "yes" ]]; then
        printf '%-16s %-28s %-15s firmada %-6s %s\n' \
            "$name" "${ZONE[$name]}" "${IP[$name]}" "${ALG[$name]}" "${DENIAL[$name]}"
    else
        printf '%-16s %-28s %-15s insegura\n' \
            "$name" "${ZONE[$name]}" "${IP[$name]}"
    fi
done
echo

echo "################ AUTORITATIVOS ################"
for name in "${names[@]}"; do
    zone="${ZONE[$name]}"
    ip="${IP[$name]}"
    echo "== $zone ($ip) =="
    printf 'SOA:     '
    dig +time=2 +tries=1 @"$ip" "$zone" SOA +short
    if [[ "${SIGN[$name]}" == "yes" ]]; then
        printf 'DNSKEY:  '
        dig +time=2 +tries=1 @"$ip" "$zone" DNSKEY +dnssec +noall +answer |
            awk '$4 == "DNSKEY" { print $1, $2, $3, $4, $5, $6, $7, $8, $9, $10 }'
    fi
    parent="${PARENT[$name]}"
    if [[ -n "$parent" && -n "${IP[$parent]:-}" ]]; then
        printf 'DS:      '
        dig +time=2 +tries=1 @"${IP[$parent]}" "$zone" DS +short
    fi
    echo
done

echo "################ RECURSIVO VALIDADOR ($SEC) ################"
for name in "${names[@]}"; do
    zone="${ZONE[$name]}"
    [[ "$zone" == "." ]] && continue
    echo "== www.$zone =="
    dig +time=3 +tries=1 @"$SEC" "www.$zone" A +dnssec +noall +comments +answer
done

echo "################ RECURSIVO SIN VALIDACION ($PLAIN) ################"
for name in "${names[@]}"; do
    zone="${ZONE[$name]}"
    [[ "$zone" == "." ]] && continue
    echo "== www.$zone =="
    dig +time=3 +tries=1 @"$PLAIN" "www.$zone" A +dnssec +noall +comments +answer
done

nsec_zone=""
nsec3_zone=""
for name in "${names[@]}"; do
    [[ "${SIGN[$name]}" == "yes" && "${ZONE[$name]}" != "." ]] || continue
    case "${DENIAL[$name]}" in
        nsec|NSEC)
            [[ -z "$nsec_zone" ]] && nsec_zone="${ZONE[$name]}"
            ;;
        nsec3:*)
            [[ -z "$nsec3_zone" ]] && nsec3_zone="${ZONE[$name]}"
            ;;
    esac
done

if [[ -n "$nsec_zone" ]]; then
    echo "################ NSEC: NO EXISTE ################"
    dig +time=3 +tries=1 @"$SEC" "noexiste.$nsec_zone" A +dnssec +noall +comments +authority
fi
if [[ -n "$nsec3_zone" ]]; then
    echo "################ NSEC3: NO EXISTE ################"
    dig +time=3 +tries=1 @"$SEC" "noexiste.$nsec3_zone" A +dnssec +noall +comments +authority
fi
