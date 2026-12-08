#!/usr/bin/env bash
# Local stdio launcher for the NetBird MCP Server.
# Loads non-empty values from .env next to this script, then runs the server.
# Real environment variables still win if you set them explicitly.
# Builds bin/mcp-netbird on first run, or when the Go sources changed.
set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f .env ]]; then
  echo "Missing .env — copy .env.example and fill in NETBIRD_API_TOKEN" >&2
  exit 1
fi

while IFS= read -r line || [[ -n "$line" ]]; do
  line="${line%$'\r'}"
  [[ "$line" =~ ^[[:space:]]*# ]] && continue
  [[ "$line" =~ ^[[:space:]]*$ ]] && continue

  key="${line%%=*}"
  value="${line#*=}"
  key="${key#"${key%%[![:space:]]*}"}"
  key="${key%"${key##*[![:space:]]}"}"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  value="${value%\"}"; value="${value#\"}"
  value="${value%\'}"; value="${value#\'}"

  [[ -z "$key" || -z "$value" ]] && continue
  export "$key=$value"
done < .env

if [[ -z "${NETBIRD_API_TOKEN:-}" ]]; then
  echo "NETBIRD_API_TOKEN is empty in .env" >&2
  exit 1
fi
if [[ "${NETBIRD_API_TOKEN}" == "REPLACE_WITH_NBP_TOKEN" ]]; then
  echo "NETBIRD_API_TOKEN in .env is still the placeholder — insert a real token" >&2
  exit 1
fi
# the binary reads NETBIRD_HOST, not NETBIRD_API_HOST (upstream README is wrong)
if [[ -z "${NETBIRD_HOST:-}" ]]; then
  echo "NETBIRD_HOST is empty in .env (e.g. netbird.lenger.cc) — without it the" >&2
  echo "server silently falls back to api.netbird.io and every call 404s" >&2
  exit 1
fi

# Keep stdout clean: MCP speaks JSON-RPC on it, so build output goes to stderr.
bin=bin/mcp-netbird
if [[ ! -x "$bin" ]] || [[ -n "$(find cmd tools *.go go.mod -newer "$bin" -print -quit 2>/dev/null)" ]]; then
  echo "building $bin …" >&2
  go build -o "$bin" ./cmd/mcp-netbird >&2
fi

exec "$bin" -t stdio
