# 복불복

여럿이(2~10명) 폰 하나를 돌려 가며 하는 복불복 게임 모음. 설치형 웹앱(PWA)이라 빌드 과정이 없다.

- 플레이: `https://bluelevel.github.io/ai-game-studio/`
- 안드로이드 크롬과 iOS 사파리(홈 화면에 추가) 모두에서 동작

## 게임

| 게임 | 방식 | 깜짝 이벤트 |
| --- | --- | --- |
| 사다리 타기 | 출발 자리가 무작위로 정해지고, 모두 같은 박자로 동시에 내려간다 | 사다리가 아래로 더 길어짐 |
| 룰렛 | 참가자 이름이 적힌 판을 돌려 화살표에 멈춘 사람이 당첨 | 한 바퀴 더 돎 |
| 달리기 경주 | 운동장 트랙 한 바퀴(계단식 출발로 모든 레인이 같은 거리), 꼴찌가 당첨 | 부스터 |
| 의자 뺏기 | 음악에 맞춰 의자 둘레를 돌다가 음악이 멈추면 다 같이 앉고, 못 앉은 사람이 당첨 | 가짜 멈춤 |
| 가위바위보 토너먼트 | 진 사람이 올라가는 토너먼트. 대결마다 두 사람이 각자 무작위로 손을 낸다 | 결승에서 비김 세 번 |
| 다같이 가위바위보 | 모두 한꺼번에 내고, 진 사람들끼리 다시 해서 마지막에 남은 한 명이 당첨 | 둘만 남은 판에서 비김 세 번 |

깜짝 이벤트는 게임마다 10% 확률로 나오는 연출이고 결과를 바꾸지 않는다. 확률은 `app.js`의 `SURPRISE`에서 바꾼다.

## 공정성

- 난수는 모두 `crypto.getRandomValues`로 만들고, 편향이 생기지 않게 뽑는다(`Math.random`은 쓰지 않음).
- 사다리·룰렛·달리기·의자 뺏기는 게임을 시작하는 순간 당첨자를 균등하게 먼저 정하고, 화면은 그 결과로 가는 연출이다. 이름, 입력 순서, 자리, 전적은 확률에 영향을 주지 않는다. 확률은 누구나 1/n.
- 가위바위보 두 게임은 예외로, 당첨자를 미리 정하지 않고 판마다 모든 사람이 각자 무작위로 손을 내는 진짜 가위바위보다.
  - 다같이 가위바위보는 모두 같은 규칙이라 누구나 1/n.
  - 토너먼트는 대진과 부전패를 라운드마다 새로 섞는다. 부전패를 받은 사람은 첫 판 없이 바로 올라가 한 판에 다 걸리므로 더 불리하다(예: 3명이면 부전패 50%, 나머지 25%).
- 게임 로직을 바꾸면 10만 판 이상 시뮬레이션으로 확률을 확인한다.

## 기능

- 홈 화면에서 참가자 이름과 캐릭터(동물 얼굴)를 정하고 게임을 고른다. 결과는 당첨자 색의 전체 화면으로 공개된다.
- 전적은 날짜별로 계속 쌓인다. **지난 기록 보기**에서 기간별(전체·30일·7일) 순위와 날짜별 기록을 보고, 판 하나만 지울 수도 있다. 앱이나 브라우저 데이터를 지우면 사라진다.
- 게임마다 배경음악과 효과음이 있다(파일 없이 합성). 홈 화면 오른쪽 위 버튼으로 끌 수 있다. 안드로이드에서는 진동도 쓰지만, 아이폰은 진동이 없으므로 진동에 기대는 연출은 없다.
- 한 번 열어 두면 오프라인에서도 실행된다.

## 기술

프레임워크·라이브러리·빌드 도구 없이 HTML, CSS, JavaScript만 쓴다.

| 쓰임 | 기술 |
| --- | --- |
| 게임 장면 | Canvas 2D (`devicePixelRatio`에 맞춰 선명하게), `requestAnimationFrame` |
| 화면·UI | DOM, CSS 변수·Flexbox·Grid·`@keyframes`, `env(safe-area-inset-*)` |
| 캐릭터 | 이모지 동물 얼굴 (이미지 파일 없음) |
| 난수 | `crypto.getRandomValues` |
| 소리·진동 | Web Audio API(오실레이터로 음악·효과음 합성), Vibration API |
| 저장 | `localStorage`, `navigator.storage.persist()` |
| 설치·오프라인 | Web App Manifest, 서비스 워커 + Cache API |
| 배포 | GitHub Pages (`main` 브랜치 루트) |

## 폰에 설치

1. GitHub 저장소 **Settings → Pages**에서 Source를 `Deploy from a branch`, Branch를 `main` / `(root)`로 저장
2. 폰에서 `https://bluelevel.github.io/ai-game-studio/` 열기
3. 안드로이드 크롬: 메뉴(⋮) → **홈 화면에 추가** (또는 **앱 설치**) / 아이폰 사파리: 공유 → **홈 화면에 추가**

## 로컬 실행

```bash
python3 -m http.server 8000
```

브라우저에서 `http://localhost:8000` 을 연다.

## 구조

- `index.html`, `style.css`, `app.js` — 화면과 게임 전부
- `sw.js`, `manifest.webmanifest`, `icons/` — 설치·오프라인용 (`sw.js`는 `rpg/`, `rpg3d/`, `companions/` 요청을 건드리지 않는다)
- `rpg-src/`, `rpg/`, `rpg3d-src/`, `rpg3d/` — 별개 게임 룬베일 (아래)
- `companions/` — 옮겨 간 게임 [생각하는 동료들](https://github.com/bluelevel/thinking-party)의 새 주소로 보내는 페이지

---

# 룬베일 (Godot 미니 RPG)

복불복과 별개인, 혼자 하는 판타지 RPG. 적을 정해 평타와 기술로 싸우며 퀘스트를 따라 레벨 5까지 성장해 동굴 보스를 쓰러뜨린다. 세계관·이름·그림은 모두 오리지널.

- 플레이 (3D, 주력): `https://bluelevel.github.io/ai-game-studio/rpg3d/`
- 플레이 (2D, 예전 버전): `https://bluelevel.github.io/ai-game-studio/rpg/`
- 내용: 마을 1곳, 사냥터 3곳(숲·언덕·고블린 야영지), 동굴 보스 1마리, 퀘스트 4개, 장비 20종(등급별 색), 자동 저장

## 조작

- 폰(세로 화면): 왼쪽 아래를 끌어 이동, 땅을 눌러 걸어가기, 적을 눌러 다가가서 자동 공격, 오른쪽 버튼으로 평타·강타·돌진·회오리·함성·물약
- PC(가로 화면): WASD/방향키 이동, 클릭으로 이동·공격·대화, 1(또는 Space) 평타, 2 강타, 3 돌진, 4 회오리, 5 함성, R 물약, Tab 대상 바꾸기, B 가방, L 퀘스트, 휠 확대, Esc 메뉴, F11 전체 화면
- 평타는 분노·쿨다운·대상 없이 언제든 쓸 수 있다 (휘두르는 동작 시간만 제한)

## 기술

- Godot 4.5 (GDScript), 웹은 스레드 없는 빌드라 GitHub Pages에서 그대로 실행된다.
- 3D 버전은 게임 규칙을 2D 좌표로 돌리고(`main.gd`), 화면만 `view3d.gd`가 쿼터뷰 3D로 그린다. 로우폴리 모델과 그림은 모두 코드로 만든다.
- 폰트는 Noto Sans KR에서 소스에 쓰인 글자만 추려 쓴다.

## 폴더

- `rpg3d-src/` → `rpg3d/` — 3D 버전 원본과 웹 내보내기 결과
- `rpg-src/` → `rpg/` — 2D 버전 원본과 웹 내보내기 결과
- `build/` — PC 실행 파일 (저장소에 넣지 않음)

## 빌드

Godot 4.5.1, 웹 내보내기 템플릿, `pip install fonttools` 가 필요하다.

```bash
GODOT=/path/to/godot FONT_SRC=/path/to/NotoSansKR-Bold.ttf rpg3d-src/build.sh
```

```bash
GODOT=/path/to/godot FONT_SRC=/path/to/NotoSansKR-Bold.ttf rpg-src/build.sh
```

PC(Windows) 실행 파일 (Windows 내보내기 템플릿 필요):

```bash
godot --headless --path rpg3d-src --export-release "Windows" ../build/windows/Runevale3D.exe
```

자동 플레이 점검 (퀘스트 4개와 보스까지 진행):

```bash
godot --headless --path rpg3d-src -s tests/smoke.gd
```
