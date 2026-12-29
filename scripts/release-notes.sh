#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# What CHANGELOG.md says about a version, for the release on GitHub: `scripts/release-notes.sh 0.4.2`. Exit status 1 if
# it says nothing.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:?usage: scripts/release-notes.sh <version>}
awk -v version="$version" '
    /^## / { if (inside) exit; inside = ($2 == "[" version "]"); next }
    /^\[[^]]+\]: / { next }
    inside && (written || NF) { print; written = 1 }
    END { exit !written }
' CHANGELOG.md || { echo "CHANGELOG.md says nothing about $version" >&2; exit 1; }
