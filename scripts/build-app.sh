#!/bin/zsh
# NetKeeper.app を組み立てる。
#   scripts/build-app.sh            build/NetKeeper.app を作る
#   scripts/build-app.sh --install  作ったあと ~/Applications/ に置く（動いていれば止めて入れ替える）
# 前の名前（TetherKeeper.app）は止めも消しもしない。両方動くと取り合うので、入れ替えは手で確かめてから。
# 署名は ad-hoc（自分の Mac だけで使う）。
# Claude Code の sandbox の中では swift build が通らないので、外で実行する。
set -euo pipefail

root=${0:A:h:h}
cd "$root"

swift build -c release --product NetKeeperApp
bin=$(swift build -c release --show-bin-path)/NetKeeperApp

app=build/NetKeeper.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/NetKeeper"
cp scripts/Info.plist "$app/Contents/Info.plist"
cp assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"   # 作り直しは swift scripts/make-icon.swift
codesign --force --sign - "$app"
codesign --verify --strict "$app"
print "作成: $root/$app"

if [[ ${1:-} == --install ]]; then
  dest=~/Applications/NetKeeper.app
  mkdir -p ~/Applications
  pkill -x NetKeeper || true
  rm -rf "$dest"
  cp -R "$app" "$dest"
  print "配置: $dest（起動は open \"$dest\"）"
fi
