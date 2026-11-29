#!/usr/bin/env bash
# Generates the Android project (not committed) and wires Firebase + app settings.
# Needs: Flutter on PATH, and env GOOGLE_SERVICES_JSON (base64 of google-services.json)
set -euo pipefail
cd "$(dirname "$0")/.."
if [ ! -d android ]; then
  flutter create --platforms=android --org com.stockwise --project-name inventory --no-pub /tmp/stockwise_scaffold
  cp -r /tmp/stockwise_scaffold/android ./android
fi
python3 tool/patch_android.py
