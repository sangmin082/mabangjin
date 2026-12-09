# 마방진 — iOS

숫자 타일을 놓아 가로·세로·대각선의 합을 모두 같게 만드는 혼자 하는 퍼즐. SwiftUI로 만든 네이티브 iOS 게임.

- Bundle ID: `com.mabangjin.game`
- 데이터 수집 없음 · 네트워크 사용 없음 · 한국어/영어

## 모드

| 모드 | 판 | 정답 |
|---|---|---|
| 퍼즐 풀기 | 3×3 ~ 7×7, 쉬움·보통·어려움. 일부 칸이 채워져 있다 | 하나뿐 |
| 오늘의 퍼즐 | 6×6 보통. 날짜가 시드라 모두 같은 판 | 하나뿐 |
| 자유 작성 | 3×3 ~ 7×7, 1만 놓인 빈 판 | 합만 맞으면 무엇이든 |
| 최종 시험 | 7×7 자유 작성 + 고대 문자 타일 + 1시간. 나가도 시간이 흐른다 | 합만 맞으면 무엇이든 |

- 난이도는 **어떤 추론으로 풀리는가**로 정한다(빈칸 수가 아니다).
  - 쉬움: 한 칸 남은 줄을 빼서 채우기만 해도 끝까지 풀린다
  - 보통: 두 칸 남은 줄의 짝, 남은 수의 범위, 들어갈 칸이 하나뿐인 수까지 써야 풀린다
  - 어려움: 해는 하나지만 위 추론만으로는 안 풀릴 수 있다(가정해 보고 모순 찾기)
- 7×7(49칸)의 빈칸은 평균 쉬움 15, 보통 21, 어려움 25칸쯤.
- 고대 문자: 기호 일곱 개. 획의 수가 값(1~7)이고, 두 기호면 `앞 × 7 + 뒤`. 설정으로 다른 모드에서도 켤 수 있다.
- 판 가장자리에는 줄마다 목표까지 남은 합이 보인다. 최종 시험에서는 맞음·틀림만 보인다.
- 진행 중인 판은 자동 저장되어 이어서 할 수 있다. 되돌리기·다시 하기·힌트(답이 하나뿐인 퍼즐만).

## 앱 구성

```
Mabangjin/
  App/      MabangjinApp.swift
  Engine/   Magic(마법상수·줄·판정, 시드 난수) Constructor(작성법) Solver(탐색·추론 풀이기)
            Puzzle(난이도·생성기) GameState(놓기·되돌리기·힌트) Glyph(고대 문자)
  Views/    HomeView / GameScreen + GameModel / BoardView(판·합계·트레이) / TileFace / RulesView / Theme / Haptics / Stats
Tests/MabangjinCoreTests/   엔진 단위 테스트 (Package.swift)
MabangjinUITests/           시뮬레이터에서 눌러 보는 테스트 + 스크린샷
scripts/                    strings.py(번역표 → xcstrings) icon.py(아이콘) asc.py(App Store Connect)
```

### 퍼즐을 만드는 법

1. 완성된 마방진을 만든다 — 3·5·7차는 샴 방식 또는 범대각(직교 라틴 방진), 4차는 무작위 탐색(880×8가지 전부),
   6차는 LUX 방식. 여기에 회전·뒤집기와 '짝을 이루는 행·열을 함께 섞기'로 변형한다.
2. 칸을 무작위 순서로 하나씩 지운다. 지울 때마다 그 난이도의 풀이기로 여전히 풀리는지 확인하고, 안 풀리면 되돌린다.
3. 시드가 같으면 어느 기기에서나 같은 퍼즐이 나온다(`SeededRandom`). 퍼즐 번호와 날짜가 시드다.

자유 작성의 1 자리는 실제 마방진에서 가져오므로 반드시 풀린다. 5×5·7×7은 범대각 마방진을 써서 1이 어느 칸에나 온다.

### 문구 고치기

화면 문구는 코드에 한국어로 쓰고, 영어는 `scripts/strings.py`의 표에 둔다.
문구를 바꾸면 `python3 scripts/strings.py`로 xcstrings를 다시 쓴다 (`--check`로 빠진 문구 확인).

## 빌드

로컬(Mac): `Mabangjin.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 주요 흐름을 눌러 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md) 참고.
