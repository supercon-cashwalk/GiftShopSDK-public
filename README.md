# GiftShop SDK

기프트샵 서비스를 매체앱에 WebView 방식으로 임베드하는 SDK입니다.  
Android(Kotlin)와 iOS(Swift) 두 플랫폼을 지원합니다.

---

## 요구사항

| | Android | iOS |
|---|---|---|
| 최소 버전 | API 26 (Android 8.0) | iOS 15.0 |
| 언어 | Kotlin 1.9+ | Swift 5.9+ |
| 빌드 도구 | Gradle 8+ | Xcode 15+ |

---

## Android

### 설치

[GitHub Releases](https://github.com/supercon-cashwalk/GiftShopSDK-public/releases/latest)에서 `GiftShopSDK.aar`를 받아 `app/libs/`에 복사한 뒤 추가합니다.

```kotlin
// app/build.gradle.kts
dependencies {
    implementation(files("libs/GiftShopSDK.aar"))
    // SDK 내부 의존성
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.0")
}
```

### 초기화

`Application.onCreate()`에서 1회 호출합니다.

```kotlin
GiftShopSDK.initialize(
    GiftShopSDKConfig(
        environment    = Environment.PRODUCTION,
        timeoutSeconds = 10
    )
)
```

### 사용법

**전체화면 방식 (Activity)**
```kotlin
GiftShopSDK.launch(
    context     = context,
    senderPhone = "01012345678"  // 선택
) { onResult ->
    myApi.fetchGiftShopJwt { jwt -> onResult(jwt) }  // 매체사 서버가 발급한 JWT, 실패하면 null
}
```

**탭/컨테이너 임베드 방식 (Fragment)**
```kotlin
val fragment = GiftShopSDK.createFragment(
    senderPhone = "01012345678"  // 선택
) { onResult ->
    myApi.fetchGiftShopJwt { jwt -> onResult(jwt) }
}
supportFragmentManager.beginTransaction()
    .replace(R.id.container, fragment)
    .commit()
```

뒤로가기 처리:
```kotlin
onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
    override fun handleOnBackPressed() {
        if (fragment.isVisible && fragment.canGoBack()) {
            fragment.goBack()
        } else {
            // 앱의 뒤로가기 처리 (이전 탭으로 이동, 앱 종료 등)
        }
    }
})
```

> targetSdk 36 이상인 앱은 Android 16부터 `onBackPressed()`가 호출되지 않으므로 `OnBackPressedCallback`을 사용합니다.

### 권한

SDK가 자동으로 선언하는 권한:
- `android.permission.INTERNET`

매체앱이 직접 선언해야 하는 권한: 없음 (연락처 선택과 1:1 문의 사진 첨부는 시스템 UI 사용)

---

## iOS

### 설치

**Swift Package Manager (Xcode)**
1. `File` → `Add Package Dependencies`
2. URL 입력: `https://github.com/supercon-cashwalk/GiftShopSDK-public`
3. `GiftShopSDK` 타겟 추가

**Swift Package Manager (Package.swift)**
```swift
dependencies: [
    .package(url: "https://github.com/supercon-cashwalk/GiftShopSDK-public", from: "2.0.3")
]
```

### Info.plist 설정

매체앱의 `Info.plist`에 아래 키를 추가합니다.

| 키 | 필요 여부 | 설명 |
|---|:---:|---|
| `NSCameraUsageDescription` | 필수 | 1:1 문의에서 "사진 찍기"를 고르면 카메라가 열립니다. 이 키가 없으면 iOS가 앱을 종료합니다 |
| `NSContactsUsageDescription` | 권장 | 없어도 연락처 선택은 동작합니다. App Store 제출 검사에서 요구할 수 있습니다 |

```xml
<key>NSCameraUsageDescription</key>
<string>1:1 문의에 첨부할 사진을 찍기 위해 사용합니다</string>
<key>NSContactsUsageDescription</key>
<string>선물 받을 연락처를 선택하기 위해 사용합니다</string>
```

### 초기화

`AppDelegate.application(_:didFinishLaunchingWithOptions:)`에서 1회 호출합니다.

```swift
GiftShopSDK.initialize(
    config: GiftShopSDKConfig(
        environment:    .production,
        timeoutSeconds: 10
    )
)
```

### 사용법

**전체화면 방식 (present)**
```swift
GiftShopSDK.launch(
    from:        self,
    senderPhone: "01012345678"  // 선택
) { completion in
    MyApi.fetchGiftShopJwt { jwt in completion(jwt) }  // 매체사 서버가 발급한 JWT, 실패하면 nil
}
```

**탭/컨테이너 임베드 방식 (addChild)**
```swift
let sdkVC = GiftShopSDK.createViewController(
    senderPhone: "01012345678"  // 선택
) { [weak self] completion in
    self?.api.fetchGiftShopJwt { jwt in completion(jwt) }
}

addChild(sdkVC)
view.addSubview(sdkVC.view)
sdkVC.view.frame = view.bounds
sdkVC.didMove(toParent: self)
```

뒤로가기 처리:
```swift
// 네비게이션 바 Back 버튼 또는 스와이프 제스처 처리
if sdkVC.canGoBack {
    sdkVC.goBack()
}
```

---

## 파라미터 설명

| 파라미터 | 타입 | 필수 | 설명 |
|---------|------|:---:|------|
| `tokenProvider` | 함수 | ✅ | 매체사 서버가 발급한 기프트샵 입장용 JWT를 넘겨주는 함수. 실패하면 nil(Android는 null) |
| `senderPhone` | String | | 발신자 전화번호 (자동 입력용) |

> JWT 발급 규격은 [docs/integration/jwt.md](./docs/integration/jwt.md)를 참고하세요.  
> 포인트 API(매체사 서버) 규격은 [docs/integration/point-api.md](./docs/integration/point-api.md)를 참고하세요.  
> JWT 서명 키와 `campaignId`는 기프트샵 담당자가 발급합니다.

---

## 환경 설정

| 값 | Android | iOS | 설명 |
|---|---|---|---|
| Production | `Environment.PRODUCTION` | `.production` | 운영 서버 |
| Staging | `Environment.STAGING` | `.staging` | 개발/테스트 서버 |

---

## 에러 처리

오류가 나면 아래와 같이 표시합니다. "다시 시도"를 누르면 `tokenProvider`를 다시 호출해 기프트샵을 다시 엽니다.

| 상황 | Android | iOS |
|------|---------|-----|
| JWT를 받지 못함 (`null`/`nil` 전달 또는 `timeoutSeconds` 초과) | "인증 오류가 발생했습니다" + 다시 시도 | "인증 오류가 발생했습니다" + 다시 시도 |
| 화면을 열지 못함 (네트워크 없음, 접속 실패 등) | "페이지를 불러올 수 없습니다" + 다시 시도 | "페이지를 불러올 수 없습니다" + 다시 시도 |
| 화면을 불러오는 중 연결이 끊김 | "페이지를 불러올 수 없습니다" + 다시 시도 | "네트워크 연결을 확인해주세요" + 다시 시도 |
| JWT 검증 실패 (서명 오류, 만료 등) | 기프트샵 화면에서 안내 | 기프트샵 화면에서 안내 |

---

## Web ↔ Native 브릿지

웹앱과 네이티브 앱 간 통신 프로토콜입니다.

| 방향 | 함수 | 설명 |
|------|------|------|
| Web → Native | `GiftShopBridge.pickContact()` | 연락처 선택 UI 열기 |
| Web → Native | `GiftShopBridge.goBack()` | 뒤로가기 |
| Web → Native | `GiftShopBridge.canGoBack()` | 뒤로가기 가능 여부 (Boolean) |
| Web → Native | `GiftShopBridge.getMyPhoneNumber()` | 발신자 번호 반환 |
| Web → Native | `GiftShopBridge.exitToApp()` | SDK 화면을 닫고 앱으로 돌아가기 (Fragment·addChild 방식은 동작 없음) |
| Web → Native | `GiftShopBridge.canExitToApp()` | `exitToApp()`으로 닫을 수 있는지 여부 (Boolean) |
| Native → Web | `window.onContactPicked(phone)` | 선택된 연락처 번호 전달 |
| Native → Web | `window.updateSenderPhone(phone)` | 발신자 번호 업데이트 |

---

## 보안

- 입장용 JWT는 매체사 서버가 발급하고, SDK는 `tokenProvider`로 받아 쓰기만 함 (서명 키는 앱에 넣지 않음)
- HTTPS 전용 통신 (HTTP 차단)
- 허용 도메인 외부 URL은 시스템 브라우저(Safari/Chrome)로 위임
- 디버그 빌드에서만 WebView 원격 디버깅 활성화
