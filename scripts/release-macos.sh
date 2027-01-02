#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# The macOS app of a release with the licences, as an archive: scripts/release-macos.sh <name.zip>
#
# Swift and Dart write the paths of source files into a program. Releases may be built on a Mac of our own, whose home
# directory names a person: the app is built from the commit in a copy outside of it, with the packages beside it. The
# archive is refused if the home directory or the account is left. As kernoid's apps do it.
set -euo pipefail

[ $# = 1 ] || { echo "usage: scripts/release-macos.sh <name.zip>" >&2; exit 2; }
cd "$(dirname "$0")/.."
mkdir -p "$(dirname "$1")"
archive="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
name=$(basename "$1" .zip)
work=$(mktemp -d /private/tmp/spezado-app.XXXXXX)
trap 'rm -rf "$work"' EXIT
mkdir "$work/app"
git archive HEAD | tar -x -C "$work/app"
cd "$work/app"

export PUB_CACHE="$work/pub"
flutter=${FLUTTER:-flutter}
"$flutter" pub get --enforce-lockfile
"$flutter" build macos --release
mkdir "$work/$name"
cp -R LICENSE LICENSES README.md CHANGELOG.md "$work/$name/"
ditto build/macos/Build/Products/Release/spezado.app "$work/$name/spezado.app"
# The home directory, and the account by itself as a word; GitHub's is called `runner`, which says nothing and is in
# every Flutter app.
if left=$(cd "$work" && LC_ALL=C grep -rlaF "$HOME" "$name"); then
  echo "::error::these files name the home directory: $left" >&2
  exit 1
fi
account=$(id -un)
if [ "$account" != runner ] && left=$(cd "$work" && LC_ALL=C grep -rlawF "$account" "$name"); then
  echo "::error::these files name the account: $left" >&2
  exit 1
fi
# The signature – ad hoc – holds, and the app and what is in it have no entitlement for debugging, which Xcode adds unless
# told otherwise: macos/Runner/Configs/Release.xcconfig. A signature that cannot be read is refused too.
signed=$work/$name/spezado.app
codesign --verify --deep --strict "$signed"
while IFS= read -r bundle; do
  rights=$(codesign -d --entitlements - "$bundle" 2>/dev/null) || { echo "::error::no signature: ${bundle##*/}" >&2; exit 1; }
  if [[ $rights == *get-task-allow* ]]; then
    echo "::error::${bundle##*/} may be debugged (com.apple.security.get-task-allow)" >&2
    exit 1
  fi
done < <(find "$signed" -name '*.app' -o -name '*.appex')
# Without the attributes macOS gives to files on a Mac in use: `unzip` makes files of them, which break the signature.
ditto -c -k --norsrc --noextattr --keepParent "$work/$name" "$archive"
