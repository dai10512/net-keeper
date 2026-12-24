set -x
export SHOT_DIR=$PWD/_shots
D=com.dai10512.NetKeeper
defaults write $D ssid "My iPhone"; defaults write $D homeEnabled -bool false; defaults write $D homeSSIDs -array "Home-WiFi-5G" "Home-WiFi"
cp _shots/Common.swift _shots/Main.swift Sources/NetKeeperApp/
sed -i '' 's/^@main$//' Sources/NetKeeperApp/App.swift
scripts/build-app.sh 2>&1 | tail -20
perl -e 'alarm 60; exec @ARGV' build/NetKeeper.app/Contents/MacOS/NetKeeper
git checkout -- Sources; rm -f Sources/NetKeeperApp/{Common,Main}.swift
scripts/build-app.sh 2>&1 | tail -3
open build/NetKeeper.app; sleep 8
osascript -e 'tell application "System Events" to tell process "NetKeeper" to click menu bar item 1 of menu bar 2' & sleep 4
screencapture -x _shots/menu_full.png
ls -la _shots
