# GiftShop SDK — iOS 연동 가이드

> 최종 수정: 2026-12-23
> 대상: GiftShop SDK를 앱에 탑재하는 매체사 iOS 개발자

Android 연동 → [android.md](./android.md) | JWT 발급 (매체사 서버) → [jwt.md](./jwt.md) | Bridge 프로토콜 → [bridge.md](./bridge.md)

---

## 1. 요구사항

| 항목 | 최솟값 |
|------|--------|
| iOS | 15.0+ |
| Swift | 5.9+ |
| Xcode | 15.0+ |
| 배포 방식 | Swift Package Manager (SPM) |

---

## 2. 설치 (SPM)

**Xcode에서 추가**

`File` → `Add Package Dependencies` → URL 입력:
```
https://github.com/supercon-cashwalk/GiftShopSDK-public
```

**Package.swift에서 추가**

```swift
dependencies: [
    .package(url: "https://github.com/supercon-cashwalk/GiftShopSDK-public", from: "2.0.3")
],
targets: [
    .target(name: "YourApp", dependencies: [
        .product(name: "GiftShopSDK", package: "GiftShopSDK-public")
    ])
]
```

---

## 3. Info.plist 설정

### 3-1. 카메라 (필수)

기프트샵 1:1 문의에는 사진을 첨부할 수 있습니다. 사용자가 "사진 찍기"를 고르면 카메라가 열리므로, 매체앱의 `Info.plist`에 아래 키를 반드시 추가해야 합니다.

```xml
<key>NSCameraUsageDescription</key>
<string>1:1 문의에 첨부할 사진을 찍기 위해 사용합니다</string>
```

> ⚠️ 이 키가 없으면 "사진 찍기"를 고를 때 iOS가 앱을 종료합니다. 사진 보관함이나 파일에서 고를 때는 권한 키가 필요 없습니다.

### 3-2. 연락처 (권장)

연락처 선택은 시스템 선택 화면(`CNContactPickerViewController`)을 사용하므로, 아래 키가 없어도 동작하고 권한 팝업도 뜨지 않습니다. 다만 SDK가 연락처 API를 참조하므로 App Store 제출 검사에서 이 키를 요구할 수 있어, 추가해 두는 것을 권장합니다.

```xml
<key>NSContactsUsageDescription</key>
<string>선물 받을 연락처를 선택하기 위해 사용합니다</string>
```

---

## 4. 초기화

`AppDelegate.application(_:didFinishLaunchingWithOptions:)`에서 1회 호출합니다.

```swift
import GiftShopSDK

GiftShopSDK.initialize(
    config: GiftShopSDKConfig(
        environment:    .production,  // 운영: .production / 테스트: .staging
        timeoutSeconds: 10            // tokenProvider가 JWT를 넘겨주기까지 기다리는 최대 초 (기본값 10)
    )
)
```

---

## 5. 기프트샵 열기

기프트샵 입장용 JWT는 매체사 서버가 발급합니다. 앱은 `tokenProvider`로 SDK에 JWT를 넘겨주기만 하면 됩니다. 서버 쪽 발급 규격은 [jwt.md](./jwt.md)를 참고하세요.

> v1에서 쓰던 `publisherId`, `campaignId`, `userId` 파라미터는 없어졌습니다. 캠페인과 회원 정보는 JWT 안에 들어갑니다.

### 5-1. Present 방식 — 전체화면

```swift
GiftShopSDK.launch(
    from:        self,                  // UIViewController
    senderPhone: "01012345678"          // 선택 — 발신자 번호 자동 입력
) { completion in
    // 로그인한 회원으로 매체사 서버에 기프트샵 입장용 JWT를 요청합니다.
    MyApi.fetchGiftShopJwt { jwt in
        completion(jwt)                 // 실패하면 nil
    }
}
```

뒤로가기 동작: WebView 히스토리 이동 → 히스토리 없으면 화면 dismiss

### 5-2. Embed 방식 — 탭/컨테이너 삽입

```swift
let giftVC = GiftShopSDK.createViewController(
    senderPhone: "01012345678"          // 선택
) { completion in
    MyApi.fetchGiftShopJwt { jwt in completion(jwt) }
}

addChild(giftVC)
containerView.addSubview(giftVC.view)
giftVC.view.translatesAutoresizingMaskIntoConstraints = false
NSLayoutConstraint.activate([
    giftVC.view.topAnchor.constraint(equalTo: containerView.topAnchor),
    giftVC.view.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
    giftVC.view.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
    giftVC.view.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
])
giftVC.didMove(toParent: self)
```

뒤로가기 직접 처리:

```swift
if giftVC.canGoBack { giftVC.goBack() }
else { /* 앱 자체 뒤로가기 */ }
```

### 5-3. 방식 비교

| | Present (`launch`) | Embed (`createViewController`) |
|---|---|---|
| UI | 전체화면 모달 | 컨테이너 삽입 |
| 뒤로가기 | dismiss | 상위 VC 제어 |
| 탭 내 사용 | 불가 | 가능 |

---

## 6. 파라미터

| 파라미터 | 필수 | 설명 |
|---------|:---:|------|
| `tokenProvider` | ✅ | 매체사 서버가 발급한 JWT를 `completion(jwt)`로 넘겨주는 함수. 실패하면 `completion(nil)` |
| `senderPhone` | | 발신자 전화번호 (미전달 시 사용자 직접 입력) |

`tokenProvider` 동작:
- SDK가 기프트샵을 열 때와 "다시 시도"를 누를 때마다 호출합니다. JWT는 매번 새로 받아 주세요.
- `completion`은 어느 스레드에서 호출해도 됩니다. 두 번 이상 호출하면 첫 번째 값만 씁니다.
- `timeoutSeconds` 안에 `completion`이 호출되지 않으면 에러 화면을 보여 줍니다.
- SDK 화면이 `tokenProvider`를 들고 있으므로, 함수 안에서 `self`를 쓸 때는 `[weak self]`로 잡아 주세요(순환 참조 방지).

> JWT 서명 키와 `campaignId`는 기프트샵 담당자가 발급합니다.

---

## 7. 권한 요약

| 항목 | 필요 여부 | 비고 |
|------|:--------:|------|
| `NSCameraUsageDescription` (Info.plist) | ✅ 필수 | 1:1 문의 "사진 찍기"에 사용. 없으면 iOS가 앱을 종료 |
| `NSContactsUsageDescription` (Info.plist) | 권장 | 없어도 동작. App Store 제출 검사에서 요구할 수 있음 |
| 런타임 연락처 권한 팝업 | 불필요 | 시스템 피커 사용 |
| 런타임 카메라 권한 팝업 | 표시됨 | "사진 찍기"를 처음 고를 때 iOS가 표시 |
| 추가 Capability | 불필요 | |

---

## 8. App Store 개인정보 선언

기프트샵이 받는 데이터는 아래와 같습니다. 스토어 개인정보 항목을 작성할 때 참고해 주세요.

| 데이터 유형 | 수집하는 때 | 목적 |
|------------|------------|------|
| 사용자 ID | 기프트샵에 들어올 때 (매체사 회원 식별자) | 앱 기능 |
| 전화번호 | 주문할 때, 1:1 문의를 등록할 때 | 앱 기능 |
| 구입 내역 | 주문할 때 | 앱 기능 |
| 고객 지원 | 1:1 문의를 등록할 때 (문의 내용) | 앱 기능 |
| 사진 또는 비디오 | 1:1 문의에 사진을 첨부할 때 (선택, 사진만) | 앱 기능 |

> SDK는 기기에서 전화번호나 기기 ID를 읽지 않습니다. 전화번호는 매체앱이 `senderPhone`으로 전달한 값이거나, 사용자가 입력하거나 연락처에서 고른 값입니다.

---

## 9. 원격 디버깅

iOS 16.4+ 기기에서 Safari 개발자 도구로 WKWebView 내부를 디버깅할 수 있습니다.

`Safari` → `개발` → `[기기명]` → `[앱명]`

디버그 빌드에서만 자동 활성화됩니다 (`isInspectable = true`).

---

## 10. 에러 처리

SDK가 내부적으로 처리하므로 매체앱 별도 처리 불필요합니다.

| 상황 | 표시 |
|------|------|
| 네트워크 없음 | 에러 화면 + 재시도 버튼 |
| JWT를 받지 못함 (`nil` 전달 또는 `timeoutSeconds` 초과) | 에러 화면 + 재시도 버튼 |
| JWT 검증 실패 (서명·만료 등) | 기프트샵 웹이 처리 (SDK 에러 화면은 뜨지 않음) |
| 페이지 로드 실패 | 에러 화면 + 재시도 버튼 |

---

## 11. 테스트

```swift
// Staging 환경 전환
GiftShopSDK.initialize(config: GiftShopSDKConfig(environment: .staging))
```

Staging에서는 기프트샵 담당자에게 받은 **Staging용** 서명 키·issuer·audience·campaignId로 매체사 서버에서 JWT를 발급하세요. 발급 방법은 [jwt.md](./jwt.md)와 같습니다.
