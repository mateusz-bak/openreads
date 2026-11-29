#!/bin/bash
# Writes the App Store Connect API key for fastlane to the given path.
# Needs KEY_ID, ISSUER_ID and KEY (base64 of the .p8) in the environment.
set -eo pipefail

(umask 077 && jq -n --arg key_id "$KEY_ID" --arg issuer_id "$ISSUER_ID" \
  --arg key "$(echo "$KEY" | base64 --decode)" \
  '{key_id: $key_id, issuer_id: $issuer_id, key: $key, in_house: false}' > "$1")
