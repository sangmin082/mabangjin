# App Store 제출 정보

스토어 문구의 원본은 `store/metadata.json`이다. 이 문서는 무엇이 자동이고 무엇을 웹에서 해야 하는지 정리한다.

## 자동으로 들어가는 것

Actions → **App Store metadata** → Run workflow 하면 아래를 App Store Connect에 넣는다 (심사 제출은 하지 않는다).

| 항목 | 값 |
|---|---|
| 이름 / 부제 (한국어) | 마방진 / 모든 줄의 합을 같게, 숫자 타일 퍼즐 |
| 이름 / 부제 (영어) | Mabangjin: Magic Squares / Make every line add up |
| 설명·키워드·프로모션 텍스트 | `store/metadata.json` (한국어, 영어) |
| 지원·마케팅 URL | https://sangmin082.github.io/mabangjin/ (Pages가 꺼져 있으면 githack 주소) |
| 개인정보 처리방침 URL | https://sangmin082.github.io/mabangjin/privacy.html |
| 카테고리 | 게임 › 퍼즐 / 보드 |
| 연령 등급 | 모든 항목 "없음" → 4+ |
| 콘텐츠 권한 | 서드파티 콘텐츠를 포함하지 않음 |
| 심사 메모 | `store/metadata.json`의 `review_notes` |
| 빌드 | 처리가 끝난 최신 1.0 빌드 |
| 가격 / 판매 국가 | 무료 / 전체 국가 (정해져 있지 않을 때만) |
| 스크린샷 | `store/screenshots/<언어>/*.png` (iPhone 6.9") |

스크린샷은 Actions → **Store screenshots**가 6.9" 시뮬레이터에서 찍어 아티팩트 `store-screenshots`로 올린다.
그 파일을 `store/screenshots/ko`, `store/screenshots/en-US`에 넣어 두면 metadata 워크플로가 올린다.

## 웹에서 해야 하는 것

- **앱 개인정보 보호**: 광고(AdMob)가 모으는 항목을 신고한다 — `docs/ADS.md`의 표대로 (API가 없다)
- **인앱결제**: 버전 페이지 › "앱 내 구입 및 구독"에서 "광고 제거"를 선택해 앱과 함께 심사에 낸다
- **앱 심사 정보 › 연락처**: 이름·전화번호·이메일 (심사팀만 본다)
- **심사용 화면 녹화**: 실제 iPhone에서 녹화해 심사 정보의 첨부 파일로 올리거나, 링크를 metadata 워크플로의 `video_url`에 넣는다
- **심사를 위해 제출**
