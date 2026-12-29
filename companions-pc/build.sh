#!/bin/sh
# 게임과 PC 실행 파일을 묶어 build/thinking-party.zip 을 만든다 (build/ 는 커밋하지 않음)
set -e
cd "$(dirname "$0")/.."
rm -rf build/thinking-party build/thinking-party.zip
mkdir -p build/thinking-party
cp companions-pc/start.bat companions-pc/start.ps1 companions-pc/읽어주세요.txt build/thinking-party/
cp -r companions build/thinking-party/game
cd build && python3 -m zipfile -c thinking-party.zip thinking-party
