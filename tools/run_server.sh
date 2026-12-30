#!/usr/bin/env bash
# Runs the online server from this copy of the repository (docs/online.md):
#   tools/run_server.sh [--port=24680] [--players=16]
cd "$(dirname "$0")/.."
exec godot --headless --path . res://scenes/net/server.tscn -- --server "$@"
