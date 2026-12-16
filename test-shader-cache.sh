#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf 'Usage: %s cold [godot options...]\n' "$0"
    printf '       %s warm CACHE_DIR [godot options...]\n' "$0"
    printf '\nCold runs clear the project shader cache (.godot/shader_cache) at launch.\n'
}

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cache_options=()

case ${1:-} in
    cold)
        shift
        cache_dir=$(mktemp -d "${TMPDIR:-/tmp}/squash-shader-cache.XXXXXXXX")
        mkdir -- "$cache_dir/data" "$cache_dir/mesa" "$cache_dir/nvidia"
        cache_options+=(--clear-shader-cache)
        printf 'Cold cache: %s\n' "$cache_dir"
        printf 'To rerun warm: %q warm %q\n' "$project_dir/test-shader-cache.sh" "$cache_dir"
        ;;
    warm)
        if [[ $# -lt 2 || ! -d $2/data || ! -d $2/mesa || ! -d $2/nvidia ]]; then
            printf 'Pass the cache directory printed by a cold run.\n' >&2
            exit 2
        fi
        cache_dir=$(cd -- "$2" && pwd)
        shift 2
        ;;
    -h|--help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

export XDG_DATA_HOME="$cache_dir/data"
export MESA_SHADER_CACHE_DISABLE=0
export MESA_SHADER_CACHE_DIR="$cache_dir/mesa"
export __GL_SHADER_DISK_CACHE=1
export __GL_SHADER_DISK_CACHE_PATH="$cache_dir/nvidia"

exec godot --path "$project_dir" "${cache_options[@]}" "$@"
