#!/bin/zsh
# Compiles the grammar engine. Needs Rust (https://rustup.rs).
set -e
cd "$(dirname "$0")/engine"
command -v cargo >/dev/null || { echo "OpenCorrect's grammar engine needs Rust: https://rustup.rs"; exit 1; }
MACOSX_DEPLOYMENT_TARGET=14.0 cargo build --release --lib --locked --target aarch64-apple-darwin
mkdir -p ../vendor
cp "${CARGO_TARGET_DIR:-target}/aarch64-apple-darwin/release/libslipcore.a" ../vendor/
