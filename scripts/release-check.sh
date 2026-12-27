#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Whether the checkout can be released as a version: `scripts/release-check.sh 0.3.0`. Says everything that is wrong,
# changes nothing. The job `candidate` of .github/workflows/release.yml runs it before anybody is asked to approve.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-}
if ! [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  echo "usage: scripts/release-check.sh <version>, e.g. 0.3.0" >&2
  exit 2
fi

wrong=0
problem() { # file, what is wrong
  wrong=$((wrong + 1))
  echo "$1: $2" >&2
  if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::error file=$1::$2"; fi
}

# The app's version carries the number of the build after a plus sign, which app stores count.
said=$(sed -n 's/^version: *//p' pubspec.yaml)
[ "${said%%+*}" = "$version" ] || problem pubspec.yaml "says version ${said:-(none)}, not $version"

# The version has its section in the changelog, the newest, with the day of the release and something in it.
heading=$(grep '^## ' CHANGELOG.md | grep -v -m 1 '^## \[Unreleased\]' || true)
if [[ "$heading " != "## [$version] "* ]]; then
  problem CHANGELOG.md "the newest section is \"$heading\", not [$version]"
elif ! [[ $heading =~ \ –\ [0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
  problem CHANGELOG.md "\"$heading\" does not end with \" – YYYY-MM-DD\""
elif ! scripts/release-notes.sh "$version" >/dev/null 2>&1; then
  problem CHANGELOG.md "nothing is written about $version"
fi

if [ "$wrong" -gt 0 ]; then
  echo "$wrong problem(s): $version cannot be released from here" >&2
  exit 1
fi
echo "$version can be released"
