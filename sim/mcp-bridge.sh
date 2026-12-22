#!/bin/bash
# MCP bridge: Flux159 kubernetes MCP server (stdio) → Streamable HTTP for Sim.
# Sim only registers remote Streamable HTTP MCP servers (docs: agents/mcp),
# so supergateway translates stdio ⇄ HTTP here.
#
# Start:  ./mcp-bridge.sh          (foreground)
# Stop:   Ctrl-C or kill the npx/supergateway process
# URL for Sim: http://host.docker.internal:8080
set -euo pipefail
exec npx -y supergateway@4.5.0 \
  --stdio "npx -y mcp-server-kubernetes" \
  --outputTransport streamableHttp \
  --host 127.0.0.1 \
  --port 8080
