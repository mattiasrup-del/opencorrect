#!/bin/zsh
set -e
cd "$(dirname "$0")"
./build.sh
pkill -x OpenCorrect || true
mkdir -p ~/Applications; rm -rf ~/Applications/OpenCorrect.app
ditto build/OpenCorrect.app ~/Applications/OpenCorrect.app
open ~/Applications/OpenCorrect.app
