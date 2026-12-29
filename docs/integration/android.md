# GiftShop SDK — Android 연동 가이드

> 최종 수정: 2026-12-23
> 대상: GiftShop SDK를 앱에 탑재하는 매체사 Android 개발자

iOS 연동 → [ios.md](./ios.md) | JWT 발급 (매체사 서버) → [jwt.md](./jwt.md) | Bridge 프로토콜 → [bridge.md](./bridge.md)

---

## 1. 요구사항

| 항목 | 최솟값 |
|------|--------|
| minSdk | 26 (Android 8.0) |
| compileSdk | 35 |
| Kotlin | 1.9+ |

---

## 2. 설치

**1) AAR 다운로드**

[GitHub Releases](https://github.com/supercon-cashwalk/GiftShopSDK-public/releases/latest)에서 `GiftShopSDK.aar`를 다운로드합니다.

**2) 프로젝트에 추가**

`GiftShopSDK.aar`를 `app/libs/`에 복사 후 `app/build.gradle.kts`에 추가합니다.

```kotlin
dependencies {
    implementation(files("libs/GiftShopSDK.aar"))
    // SDK 내부 의존성
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.0")
}
```

---

## 3. 초기화

`Application.onCreate()`에서 1회 호출합니다.

```kotlin
import com.ourcompany.sdk.api.GiftShopSDK
import com.ourcompany.sdk.api.GiftShopSDKConfig
import com.ourcompany.sdk.api.Environment

GiftShopSDK.initialize(
    GiftShopSDKConfig(
        environment    = Environment.PRODUCTION,  // 운영: PRODUCTION / 테스트: STAGING
        timeoutSeconds = 10                       // tokenProvider가 JWT를 넘겨주기까지 기다리는 최대 초 (기본값 10)
    )
)
```

---

## 4. 기프트샵 열기

기프트샵 입장용 JWT는 매체사 서버가 발급합니다. 앱은 `tokenProvider`로 SDK에 JWT를 넘겨주기만 하면 됩니다. 서버 쪽 발급 규격은 [jwt.md](./jwt.md)를 참고하세요.

> v1에서 쓰던 `publisherId`, `campaignId`, `userId` 파라미터는 없어졌습니다. 캠페인과 회원 정보는 JWT 안에 들어갑니다.

### 4-1. Activity 방식 — 전체화면

```kotlin
GiftShopSDK.launch(
    context     = context,
    senderPhone = "01012345678"       // 선택 — 발신자 번호 자동 입력
) { onResult ->
    // 로그인한 회원으로 매체사 서버에 기프트샵 입장용 JWT를 요청합니다.
    myApi.fetchGiftShopJwt { jwt ->
        onResult(jwt)                 // 실패하면 null
    }
}
```

뒤로가기 동작: WebView 히스토리 이동 → 히스토리 없으면 Activity 종료

### 4-2. Fragment 방식 — 탭/컨테이너 삽입

```kotlin
val fragment = GiftShopSDK.createFragment(
    senderPhone = "01012345678"       // 선택
) { onResult ->
    myApi.fetchGiftShopJwt { jwt -> onResult(jwt) }
}

supportFragmentManager.beginTransaction()
    .replace(R.id.container, fragment)
    .commit()
```

뒤로가기 직접 처리 (Fragment를 담은 Activity):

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

### 4-3. 방식 비교

| | Activity (`launch`) | Fragment (`createFragment`) |
|---|---|---|
| UI | 전체화면 새 Activity | 컨테이너 삽입 |
| 뒤로가기 | Activity 종료 | Activity 유지 |
| 탭 내 사용 | 불가 | 가능 |

---

## 5. 파라미터

| 파라미터 | 필수 | 설명 |
|---------|:---:|------|
| `tokenProvider` | ✅ | 매체사 서버가 발급한 JWT를 `onResult(jwt)`로 넘겨주는 함수. 실패하면 `onResult(null)` |
| `senderPhone` | | 발신자 전화번호 (미전달 시 사용자 직접 입력) |

`tokenProvider` 동작:
- SDK가 기프트샵을 열 때와 "다시 시도"를 누를 때마다 메인 스레드에서 호출합니다. JWT는 매번 새로 받아 주세요.
- `onResult`는 어느 스레드에서 호출해도 됩니다. 두 번 이상 호출하면 첫 번째 값만 씁니다.
- `timeoutSeconds` 안에 `onResult`가 호출되지 않으면 에러 화면을 보여 줍니다.
- SDK가 마지막으로 넘긴 `tokenProvider`를 보관하므로, 안에서 Activity·Fragment를 직접 참조하지 마세요(메모리 누수 방지).

> JWT 서명 키와 `campaignId`는 기프트샵 담당자가 발급합니다.

---

## 6. 권한

SDK가 자동 선언하는 권한:

```xml
<uses-permission android:name="android.permission.INTERNET" />
```

매체앱이 별도 선언할 권한: **없음**
- 연락처 선택은 시스템 피커(`Intent.ACTION_PICK`) 사용 → `READ_CONTACTS` 불필요
- 1:1 문의 사진 첨부는 시스템 선택 화면(`Intent.ACTION_GET_CONTENT`)에서 저장된 사진을 고르는 방식 → 저장소·카메라 권한 불필요

> 사진 첨부는 SDK 2.0.3부터 지원합니다. 2.0.2 이하에서는 사진 첨부 버튼을 눌러도 선택 화면이 열리지 않습니다.

---

## 7. 네트워크 설정

SDK는 매체앱의 네트워크 보안 설정(`networkSecurityConfig`, `usesCleartextTraffic`)을 바꾸지 않습니다. 기프트샵 화면은 `https://*.mysticbox.kr` 주소만 WebView에서 열고, 그 밖의 주소는 시스템 브라우저로 넘깁니다. 매체앱에서 따로 설정할 것은 없습니다.

> 2.0.1 이하 SDK는 매니페스트에 `networkSecurityConfig`를 선언해서, 매체앱에 같은 속성이 있으면 `tools:replace`가 필요했습니다.

---

## 8. Google Play 데이터 보안 선언

기프트샵이 받는 데이터는 아래와 같습니다. 스토어 개인정보 항목을 작성할 때 참고해 주세요.

| 데이터 유형 | 수집하는 때 | 목적 |
|------------|------------|------|
| 사용자 ID | 기프트샵에 들어올 때 (매체사 회원 식별자) | 앱 기능 |
| 전화번호 | 주문할 때, 1:1 문의를 등록할 때 | 앱 기능 |
| 구매 내역 | 주문할 때 | 앱 기능 |
| 기타 사용자 제작 콘텐츠 | 1:1 문의를 등록할 때 (문의 내용) | 앱 기능 |
| 사진 | 1:1 문의에 사진을 첨부할 때 (선택) | 앱 기능 |

> SDK는 기기에서 전화번호나 기기 ID를 읽지 않습니다. 전화번호는 매체앱이 `senderPhone`으로 전달한 값이거나, 사용자가 입력하거나 연락처에서 고른 값입니다.

---

## 9. 에러 처리

| 상황 | 표시 |
|------|------|
| JWT를 받지 못함 (`null` 전달 또는 `timeoutSeconds` 초과) | 에러 화면("인증 오류가 발생했습니다") + "다시 시도" 버튼 |
| 화면을 열지 못함 (네트워크 없음, 접속 실패, 불러오는 중 연결 끊김 등) | 에러 화면("페이지를 불러올 수 없습니다") + "다시 시도" 버튼 |
| JWT 검증 실패 (서명·만료 등) | 기프트샵 웹이 처리 (SDK 에러 화면은 뜨지 않음) |

"다시 시도"를 누르면 SDK가 `tokenProvider`를 다시 호출해 기프트샵을 다시 엽니다.

---

## 10. 테스트

```kotlin
// Staging 환경 전환
GiftShopSDK.initialize(GiftShopSDKConfig(environment = Environment.STAGING))
```

Staging에서는 기프트샵 담당자에게 받은 **Staging용** 서명 키·issuer·audience·campaignId로 매체사 서버에서 JWT를 발급하세요. 발급 방법은 [jwt.md](./jwt.md)와 같습니다.
