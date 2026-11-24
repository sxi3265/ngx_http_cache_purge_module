#!/usr/bin/env bash

set -euo pipefail

nginx_source="$(cd "${1:?Usage: apply-nginx-patches.sh <nginx-source>}" && pwd)"
module_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

while read -r feature source patches; do
    if grep -q "^#define $feature " "$nginx_source/src/http/ngx_http_cache.h"; then
        echo "Legacy $feature patch; apply patches to a fresh nginx source tree" >&2
        exit 1
    fi

    if grep -Fqx "#if ($feature)" "$nginx_source/$source"; then
        direction=--reverse
    else
        direction=--forward
    fi

    read -r -a candidates <<< "$patches"
    selected=""
    for candidate in "${candidates[@]}"; do
        if patch --dry-run --force "$direction" --fuzz=0 -d "$nginx_source" -p1 \
            < "$module_root/patches/$candidate" >/dev/null 2>&1
        then
            selected="$candidate"
            break
        fi
    done

    if [[ -z "$selected" ]]; then
        echo "No compatible $feature patch for this nginx source" >&2
        exit 1
    fi

    if [[ "$direction" == --forward ]]; then
        patch --batch --forward --fuzz=0 -d "$nginx_source" -p1 \
            < "$module_root/patches/$selected"
    fi
done < "$module_root/patches/series"
