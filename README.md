# 복불복

여럿이(2~10명) 폰 하나를 돌려 가며 하는 복불복 게임 모음. 설치형 웹앱(PWA)이라 빌드 과정이 없다.

| 게임 | 방식 |
| --- | --- |
| 사다리 타기 | 각자 출발 자리를 고르면 사다리와 결과가 만들어지고, 한 명씩 내려간다 |
| 룰렛 | 참가자 이름이 적힌 판을 돌려 화살표에 멈춘 사람이 당첨 |
| 달리기 경주 | 모두 동시에 출발해 꼴찌로 남는 사람이 당첨 |
| 의자 뺏기 | 음악에 맞춰 의자 둘레를 돌다가 음악이 멈추면 다 같이 앉고, 못 앉은 사람이 당첨 |

게임마다 25% 확률로 깜짝 이벤트가 나온다(사다리가 더 길어짐, 룰렛이 한 바퀴 더 돎, 달리기 부스터, 의자 뺏기 가짜 멈춤). 결과는 이벤트와 무관하게 먼저 정해지므로 확률은 언제나 1/n 이다. 확률은 `app.js`의 `SURPRISE`에서 바꾼다.

홈 화면에서 참가자 이름과 캐릭터(얼굴)를 정하고 게임을 고른다. 한 판에 한 명이 당첨되고, 결과는 당첨자 색의 전체 화면으로 공개된다. 참가자 목록과 전적은 폰(브라우저 저장소)에 저장된다. 전적은 날짜별로 계속 쌓이고, 홈 화면의 **지난 기록 보기**에서 기간별(전체·30일·7일) 순위와 날짜별 기록을 볼 수 있다. 지우기 전까지 남는다(앱 삭제·브라우저 데이터 삭제 시에는 사라짐). 효과음은 파일 없이 합성하고 홈 화면 오른쪽 위 버튼으로 끌 수 있다.

## 폰에 설치

1. GitHub 저장소 **Settings → Pages**에서 Source를 `Deploy from a branch`, Branch를 `main` / `(root)`로 저장
2. 폰 크롬에서 `https://bluelevel.github.io/ai-game-studio/` 열기
3. 메뉴(⋮) → **홈 화면에 추가** (또는 **앱 설치**)

한 번 열어 두면 오프라인에서도 실행된다.

## 로컬 실행

```bash
python3 -m http.server 8000
# http://localhost:8000
```

## 구조

- `index.html`, `style.css`, `app.js` — 화면과 게임 전부
- `sw.js`, `manifest.webmanifest`, `icons/` — 설치·오프라인용

## 룬베일 (Godot 미니 RPG)

혼자 하는 폰용 판타지 RPG. 탭으로 적을 정하고 기술 버튼으로 싸우며, 퀘스트를 따라 레벨 5까지 성장해 동굴 보스를 쓰러뜨린다.

- 플레이 (3D): `https://bluelevel.github.io/ai-game-studio/rpg3d/`
- 플레이 (2D): `https://bluelevel.github.io/ai-game-studio/rpg/`
- 조작(폰): 왼쪽 아래를 끌어 이동, 땅을 눌러 걸어가기, 적을 눌러 자동 공격, 오른쪽 버튼으로 기술(강타·돌진·회오리·함성)과 물약
- 내용: 마을 1곳, 사냥터 3곳(숲·언덕·고블린 야영지), 동굴 보스 1마리, 퀘스트 4개, 장비 20종(등급별 색), 저장 자동
- `rpg-src/` — Godot 4.5 프로젝트 원본 (그림은 전부 코드로 그림, 폰트는 Noto Sans KR에서 쓰는 글자만 추림)
- `rpg/` — 웹으로 내보낸 결과물 (GitHub Pages가 그대로 제공)
- 조작(PC·가로 화면): WASD/방향키 이동, 클릭으로 이동·공격·대화, 1 평타(제약 없음) 2 강타 3 돌진 4 회오리 5 함성 R 물약, Tab 대상 바꾸기, B 가방, L 퀘스트, 휠 확대, Esc 메뉴, F11 전체 화면
- PC(Windows) 실행 파일: `godot --headless --path rpg3d-src --export-release "Windows" ../build/windows/Runevale3D.exe` (결과물 build/ 는 저장소에 넣지 않음)
- `rpg3d-src/`, `rpg3d/` — 3D 버전. 게임 규칙은 2D와 같은 코드로 돌리고(`main.gd`), 화면만 `view3d.gd`가 쿼터뷰 3D로 그린다 (로우폴리 모델도 코드로 만듦)

다시 빌드하기 (Godot 4.5.1 과 웹 템플릿, `pip install fonttools` 필요):

```bash
GODOT=/path/to/godot FONT_SRC=/path/to/NotoSansKR-Bold.ttf rpg-src/build.sh
GODOT=/path/to/godot FONT_SRC=/path/to/NotoSansKR-Bold.ttf rpg3d-src/build.sh
```

자동 플레이 점검 (퀘스트 4개와 보스까지 진행):

```bash
godot --headless --path rpg-src -s tests/smoke.gd
```

## 생각하는 동료들 (턴제 RPG)

동료 셋이 성격, 관계, 기억에 따라 스스로 행동하는 턴제 RPG. 빌드 없는 HTML/CSS/JS.

- 플레이(폰, PC): `https://bluelevel.github.io/ai-game-studio/companions/` (크롬 메뉴 → 홈 화면에 추가, 아이폰은 사파리 공유 → 홈 화면에 추가)
- `companions/` — 게임. `rules.js` 규칙, `ai.js` 성격과 AI 연결, `ui.js` 화면, `fx.js` 동작과 효과음, `save.js` 저장
- `companions-pc/` — 내장 AI로 하는 Windows용 실행 파일. `companions-pc/build.sh`가 게임과 묶어 zip을 만든다
- 주소로 여는 버전에는 아직 AI가 연결되어 있지 않아 동료가 저장된 기본 행동으로 움직인다
- 글꼴: Black Han Sans (SIL OFL 1.1), 한글 2350자로 줄여서 사용
