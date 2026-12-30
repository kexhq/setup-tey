#!/usr/bin/env bash
# Installs Erlang on Ubuntu and Debian. The packages are kept in
# ~/.cache/tey-erlang, and downloaded only when they aren't there yet.
set -euo pipefail

packages="$HOME/.cache/tey-erlang"

# Ubuntu's servers sometimes hang for minutes, so a try is stopped after 90
# seconds. The next one keeps the packages that are already downloaded.
retry() {
  for _ in 1 2 3 4; do
    sudo timeout --kill-after=5 90 "$@" && return
    echo "::warning::Failed or took too long, trying again: $*"
  done
  return 1
}

if ! ls "$packages"/*.deb > /dev/null 2>&1; then
  mkdir -p "$packages/partial"
  retry apt-get update -qq
  # Not erlang-base: that has no crypto, which `tey install` needs to check the
  # dependencies it downloads, and no ssl and inets, which Kex needs for HTTP.
  retry apt-get install -y --no-install-recommends --download-only \
    -o Dir::Cache::archives="$packages" erlang-nox
  sudo rm -rf "$packages/partial" "$packages/lock"
fi

sudo dpkg --install "$packages"/*.deb
