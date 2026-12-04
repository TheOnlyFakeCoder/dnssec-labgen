#!/usr/bin/env bash
set -euo pipefail

LAB="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$LAB/lab.conf"
TREE="$LAB/.lab-tree"
TTL=86400
SERIAL="$(date +%Y%m%d%H)"

if [[ ! -f "$MANIFEST" ]]; then
    echo "Falta $MANIFEST; genere el manifiesto con dnssec-labgen" >&2
    exit 1
fi

cd "$LAB"

declare -A ZONE IP SIGN PARENT ALG DENIAL
names=()

while IFS='|' read -r name zone ip parent sign denial alg ds bad; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    names+=("$name")
    ZONE["$name"]="$zone"
    IP["$name"]="$ip"
    SIGN["$name"]="$sign"
    PARENT["$name"]="$parent"
    ALG["$name"]="$alg"
    DENIAL["$name"]="$denial"
done <"$MANIFEST"

if [[ "${#names[@]}" -eq 0 ]]; then
    echo "$MANIFEST no contiene zonas" >&2
    exit 1
fi

remove_old_tree() {
    local old
    if [[ -f "$TREE" ]]; then
        while IFS= read -r old; do
            [[ -n "$old" ]] || continue
            [[ -n "${ZONE[$old]:-}" ]] && continue
            rm -rf "$LAB/$old"
        done <"$TREE"
    fi

    local dir base
    for dir in "$LAB"/*/; do
        base="$(basename "$dir")"
        case "$base" in
            backup|captures|evidence|keys|bin|recursive-*|.*) continue ;;
        esac
        if [[ -f "$dir/named.conf" ]] &&
            [[ -f "$dir/zones/db.$base" || -f "$dir/zones/db.$base.signed" ]] &&
            [[ -z "${ZONE[$base]:-}" ]]; then
            rm -rf "$dir"
        fi
    done
}

remove_old_tree

for name in "${names[@]}"; do
    zone="${ZONE[$name]}"
    ip="${IP[$name]}"
    mkdir -p "$LAB/$name/zones"

    if [[ "$zone" == "." ]]; then
        ns="ns.root."
        admin="admin.root."
    else
        ns="ns.$zone"
        admin="admin.$zone"
    fi

    {
        echo "\$TTL $TTL"
        echo
        echo "@ IN SOA $ns $admin ("
        echo "    $SERIAL"
        echo "    3600"
        echo "    900"
        echo "    604800"
        echo "    86400"
        echo ")"
        echo
        echo "@ IN NS $ns"
        echo
        echo "$ns IN A $ip"
        if [[ "$zone" != "." ]]; then
            echo "www.$zone IN A $ip"
        fi
    } >"$LAB/$name/zones/db.$name"
done

for name in "${names[@]}"; do
    parent="${PARENT[$name]}"
    [[ -n "$parent" ]] || continue
    zone="${ZONE[$name]}"
    ip="${IP[$name]}"
    parent_file="$LAB/$parent/zones/db.$parent"
    [[ -f "$parent_file" ]] || continue
    {
        echo
        echo "; delegacion $zone"
        echo "$zone IN NS ns.$zone"
        echo "ns.$zone IN A $ip"
    } >>"$parent_file"
done

for name in "${names[@]}"; do
    zone="${ZONE[$name]}"
    ip="${IP[$name]}"
    sign="${SIGN[$name]}"
    zone_decl="$zone"
    [[ "$zone" != "." ]] && zone_decl="${zone%.}"
    file="zones/db.$name"
    [[ "$sign" == "yes" ]] && file="zones/db.$name.signed"

    cat >"$LAB/$name/named.conf" <<EOF
options {
    directory "$name";
    pid-file "named.pid";
    session-keyfile "session.key";

    listen-on { $ip; };
    listen-on-v6 { none; };

    recursion no;
    dnssec-validation no;
    allow-query { any; };
};

zone "$zone_decl" {
    type primary;
    file "$file";
};
EOF
done

root_ip=""
for name in "${names[@]}"; do
    if [[ "${ZONE[$name]}" == "." ]]; then
        root_ip="${IP[$name]}"
        break
    fi
done

if [[ -z "$root_ip" ]]; then
    echo "El manifiesto no define una raiz (zona .)" >&2
    exit 1
fi

for rec in recursive-secure recursive-insecure; do
    mkdir -p "$LAB/$rec/zones"
    cat >"$LAB/$rec/zones/db.root.hints" <<EOF
\$TTL $TTL

. IN NS ns.root.

ns.root. IN A $root_ip
EOF

    if [[ "$rec" == "recursive-secure" ]]; then
        rec_ip=172.40.0.100
        validation=yes
        anchor='include "trust-anchors.conf";'
    else
        rec_ip=172.40.0.101
        validation=no
        anchor=""
    fi

    {
        cat <<EOF
options {
    directory "$rec";
    pid-file "named.pid";
    session-keyfile "session.key";

    listen-on { $rec_ip; };
    listen-on-v6 { none; };

    recursion yes;

    allow-recursion {
        172.40.0.0/24;
    };

    allow-query {
        172.40.0.0/24;
    };

    dnssec-validation $validation;

    query-source address $rec_ip;
    qname-minimization off;
};

EOF
        if [[ -n "$anchor" ]]; then
            echo "$anchor"
            echo
        fi
        cat <<EOF
zone "." {
    type hint;
    file "zones/db.root.hints";
};
EOF
    } >"$LAB/$rec/named.conf"
done

printf '%s\n' "${names[@]}" >"$TREE"

echo "Arbol generado: ${#names[@]} zonas en $LAB"
for name in "${names[@]}"; do
    printf '  %-16s %-28s %-15s %s\n' \
        "$name" "${ZONE[$name]}" "${IP[$name]}" \
        "$([[ "${SIGN[$name]}" == yes ]] && echo firmada || echo insegura)"
done
