# 광고와 광고 제거

## 들어 있는 것

| 무엇 | 어디서 | 코드 |
|---|---|---|
| 배너 (320×50) | 게임 화면 맨 아래. 최종 시험에는 없음 | `BannerSlot` (`Mabangjin/Store/Ads.swift`) |
| 전면 광고 | 결과 창에서 "다음 퍼즐"·"홈으로"를 누를 때. 두 판을 끝낼 때마다, 90초 이상 간격 | `Ads.interstitialIfDue` |
| 보상형 광고 | 힌트를 다 썼을 때. 한 번 보면 힌트 3개 | `Ads.showRewarded`, `HintBank` |
| 광고 제거 | 홈 화면 메뉴 아래. 비소모성, 복원 가능 | `Mabangjin/Store/Store.swift` |

- 힌트는 3개로 시작한다. 광고가 준비되지 않았으면(오프라인 등) 막지 않고 힌트를 준다.
- 광고 제거를 사면 배너·전면 광고가 사라지고 힌트 제한도 없어진다.
- 처음 실행하면 (필요한 지역에서) 구글 동의 창과 iOS 추적 허용 창이 뜬 뒤 광고가 시작된다.

## 출시 전에: 테스트 ID를 실제 ID로

지금 들어 있는 ID는 구글이 공개한 **테스트용**이다. 테스트 광고만 나오고 수익은 없다.

1. [AdMob](https://apps.admob.com)에서 iOS 앱 "마방진"을 추가한다 → **앱 ID** (`ca-app-pub-…~…`)
2. 광고 단위를 셋 만든다: 배너, 전면, 보상형 → 각각의 **광고 단위 ID** (`ca-app-pub-…/…`)
3. 바꿀 곳
   - `Mabangjin/Info.plist`의 `GADApplicationIdentifier` ← 앱 ID
   - `Mabangjin/Store/Ads.swift`의 `AdUnit.banner / interstitial / rewarded` ← 광고 단위 ID
4. AdMob › 개인 정보 보호 및 메시지에서 유럽(GDPR) 동의 메시지를 만든다. 만들지 않으면 유럽에서는 광고가 제한된다.
5. 앱이 스토어에 나오면 AdMob에서 앱을 스토어와 연결하고, 개발자 웹사이트에 `app-ads.txt`를 둔다.

실제 ID를 넣은 뒤 개발 중인 자기 기기에서 광고를 누르면 계정이 정지될 수 있다. AdMob에 테스트 기기를 등록해 둔다.

## App Store Connect

- **인앱결제 상품**: `store/metadata.json`의 `iap` → Actions의 **App Store metadata**가 만든다
  (상품 ID `com.mabangjin.game.removeads`, 이름·설명, 가격, 판매 국가, 심사용 스크린샷).
  유료 앱 계약(계약·세금·금융)이 활성 상태여야 한다.
- **첫 인앱결제는 앱과 함께 심사에 낸다**: 버전 페이지 › "앱 내 구입 및 구독"에서 선택.
- **연령 등급**: "광고 있음"으로 넣는다 (워크플로가 처리).
- **앱 개인정보 보호** (웹에서 직접): "데이터를 수집함"을 고르고 아래를 신고한다.

| 데이터 유형 | 용도 | 사용자와 연결 | 추적에 사용 |
|---|---|---|---|
| 식별자 › 기기 ID | 서드파티 광고, 분석 | 아니요 | 예 |
| 사용 데이터 › 광고 데이터 | 서드파티 광고, 분석 | 아니요 | 예 |
| 사용 데이터 › 제품 상호작용 | 서드파티 광고, 분석 | 아니요 | 예 |
| 위치 › 대략적인 위치 | 서드파티 광고 | 아니요 | 아니요 |
| 진단 › 충돌 데이터, 성능 데이터 | 분석 | 아니요 | 아니요 |

구글의 안내: <https://developers.google.com/admob/ios/privacy/data-disclosure>

## 테스트

- UI 테스트는 `-uiTestReset`으로 광고와 힌트 제한을 끈다.
- `AdGateTests`는 `-uiTestAds`를 더해 힌트 제한만 켠다 (광고 SDK는 시작하지 않는다).
