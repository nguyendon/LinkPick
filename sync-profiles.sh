#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
xcrun swiftc -swift-version 6 -warnings-as-errors Routing.swift Import.swift -o "$stage/import"
"$stage/import"
