#!/bin/bash
# App Store release notes from the changelog, without lines about other platforms
# --dropped lists those lines for the release PR
set -eo pipefail

pattern='android|google play|play store|f-droid|fdroid|windows|linux|apk|obtainium'

if [ "$1" = "--dropped" ]; then
  grep -i -E "$pattern" "$2" || true
  exit 0
fi

notes="$(grep -v -i -E "$pattern" "$1" || true)"
printf '%s' "${notes:-- Bug fixes and improvements}"
