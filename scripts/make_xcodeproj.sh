#!/bin/bash
# Erzeugt Nucleon.xcodeproj aus project.yml und öffnet es in Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGen fehlt, installiere über Homebrew …"
  brew install xcodegen
fi

xcodegen generate
open Nucleon.xcodeproj
