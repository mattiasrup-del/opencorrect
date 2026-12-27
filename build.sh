#!/bin/zsh
# Builds OpenCorrect.app. The grammar engine is compiled once, then reused from vendor/libslipcore.a;
# run ./build-engine.sh yourself if you change engine/.
set -e
cd "$(dirname "$0")"
[[ -f vendor/libslipcore.a ]] || ./build-engine.sh
APP=build/OpenCorrect.app
rm -rf $APP; mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -import-objc-header app/Bridge.h app/*.swift \
  vendor/libslipcore.a -lsqlite3 -Xlinker -dead_strip -o $APP/Contents/MacOS/OpenCorrect
strip -x $APP/Contents/MacOS/OpenCorrect
cp app/Info.plist $APP/Contents/Info.plist
cp LICENSE THIRD_PARTY_LICENSES.txt $APP/Contents/Resources/
# A real signing identity keeps the Accessibility permission across rebuilds. SIGN=- forces an
# ad hoc signature, which is what releases use (a development certificate has your name in it).
SIGN=${SIGN:-$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')}
codesign --force --sign "${SIGN:--}" $APP
echo "built $APP ($(du -sh $APP | cut -f1))"
