#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/lib/util.sh"
for f in "$HERE"/plugins/*.sh; do
  source "$f"
done

greet_user "$1"
plugin_hello
echo $1
