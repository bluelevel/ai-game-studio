#!/bin/bash
# 사용법: GODOT=/path/to/godot ./build.sh
# 1) 소스에 쓰인 글자만 남긴 한글 폰트 만들기  2) 웹으로 내보내기 → ../rpg3d/
set -e
cd "$(dirname "$0")"
GODOT=${GODOT:-godot}
FONT_SRC=${FONT_SRC:-NotoSansKR-Bold.ttf}
CHARS=$(mktemp)
CHARS="$CHARS" python3 - <<'PY'
import glob, os
chars = set(chr(c) for c in range(32, 127))
chars |= set("·…▲▼◆★☆←→↑↓×%‰「」『』“”‘’")
for f in glob.glob('scripts/*.gd'):
    chars |= set(open(f, encoding='utf-8').read())
open(os.environ['CHARS'], 'w', encoding='utf-8').write(''.join(sorted(c for c in chars if c.isprintable())))
PY
pyftsubset "$FONT_SRC" --text-file="$CHARS" --output-file=fonts/kr.ttf --layout-features='*'
"$GODOT" --headless --import >/dev/null 2>&1 || true
mkdir -p ../rpg3d
"$GODOT" --headless --export-release "Web" ../rpg3d/index.html
rm -f "$CHARS"
