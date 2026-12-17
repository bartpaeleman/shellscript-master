#!/usr/bin/env bash
# Double-clickable macOS Terminal launcher for scripter
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1
exec ./scripter "$@"
