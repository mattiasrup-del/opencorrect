#!/bin/zsh
set -e
cd "$(dirname "$0")"
./build.sh
pkill -x Slipup || true
mkdir -p ~/Applications; rm -rf ~/Applications/Slipup.app
ditto build/Slipup.app ~/Applications/Slipup.app
open ~/Applications/Slipup.app
