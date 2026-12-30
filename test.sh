#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
xcrun swift-format lint --strict ./*.swift packaging/*.swift
xcrun swiftc -swift-version 6 -warnings-as-errors -typecheck Routing.swift Views.swift App.swift
xcrun swiftc -swift-version 6 -warnings-as-errors -typecheck Routing.swift Import.swift
xcrun swiftc -swift-version 6 -warnings-as-errors Routing.swift Views.swift Tests.swift -o "$stage/tests"
"$stage/tests" "$@"
