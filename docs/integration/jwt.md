# GiftShop SDK — 입장용 JWT 발급 가이드 (매체사 서버)

> 최종 수정: 2026-12-23
> 대상: 기프트샵 입장용 JWT를 발급하는 매체사 서버 개발자

Android 연동 → [android.md](./android.md) | iOS 연동 → [ios.md](./ios.md)

---

## 1. 흐름

SDK는 JWT를 직접 발급받지 않습니다. 매체사 서버가 로그인한 회원을 확인한 뒤 JWT를 만들고, 매체사 앱이 그 JWT를 SDK에 넘깁니다.

```
매체사 앱 ──(로그인 상태로 요청)──▶ 매체사 서버 ──(JWT)──▶ 매체사 앱 ──(tokenProvider)──▶ SDK ──▶ 기프트샵
```

1. 매체사 앱이 로그인한 상태로 매체사 서버에 기프트샵 입장용 JWT를 요청합니다.
2. 매체사 서버가 로그인한 회원이 맞는지 확인하고, 아래 규격으로 JWT를 만들어 돌려줍니다.
3. 매체사 앱이 `tokenProvider`로 JWT를 SDK에 넘깁니다.
4. 기프트샵 서버가 JWT 서명을 확인한 뒤 회원을 로그인시킵니다.

SDK는 기프트샵을 열 때와 사용자가 "다시 시도"를 누를 때마다 `tokenProvider`를 호출합니다. JWT는 매번 새로 발급해 주세요.

---

## 2. 사전 준비

기프트샵 담당자에게 캠페인별로 아래 값을 받습니다. Staging과 Production 값은 서로 다릅니다.

| 값 | 설명 |
|----|------|
| `campaignId` | 캠페인 번호 |
| 서명 키 (secret) | HS256 서명에 쓰는 비밀 키 |
| `iss` (issuer) | JWT 발급자 값 |
| `aud` (audience) | JWT 대상 값 |

> ⚠️ 서명 키는 **매체사 서버에만** 보관하세요. 앱에 넣거나 로그에 남기면 누구나 다른 회원의 JWT를 만들 수 있습니다.

---

## 3. JWT 규격

**헤더**

```json
{ "alg": "HS256", "typ": "JWT" }
```

**페이로드**

| 클레임 | 타입 | 필수 | 설명 |
|--------|------|:---:|------|
| `campaignId` | number | ✅ | 캠페인 번호 |
| `userId` | string | ✅ | 매체사 회원 고유 식별자. 기프트샵이 포인트 조회·차감을 요청할 때 이 값을 그대로 보냅니다 |
| `iss` | string | ✅ | 발급받은 issuer |
| `aud` | string | ✅ | 발급받은 audience |
| `iat` | number | ✅ | 발급 시각 (Unix 초) |
| `exp` | number | ✅ | 만료 시각 (Unix 초). `iat` 이후 24시간 이내여야 하며, 발급 후 60초를 권장합니다 |
| `jti` | string | ✅ | 토큰 고유 ID (UUID 등). 빈 값이면 거절합니다 |

- `exp`, `iat`, `jti` 중 하나라도 없으면 거절합니다.
- `exp`가 지났거나, `iat`로부터 24시간이 지났거나, `exp`가 `iat`보다 24시간 넘게 뒤면 거절합니다.
- `iss`, `aud`가 발급받은 값과 다르거나 서명이 맞지 않으면 거절합니다.
- 서버 간 시각 차이는 5초까지 허용합니다.

---

## 4. 발급 예시 (Node.js)

```js
import { randomUUID } from 'node:crypto';
import jwt from 'jsonwebtoken';

// 로그인 세션으로 회원을 확인한 뒤 호출합니다.
function issueGiftShopJwt(member) {
  return jwt.sign(
    { campaignId: 1234, userId: member.id },
    process.env.GIFTSHOP_JWT_SECRET,
    {
      algorithm: 'HS256',
      issuer: process.env.GIFTSHOP_JWT_ISSUER,
      audience: process.env.GIFTSHOP_JWT_AUDIENCE,
      expiresIn: 60,
      jwtid: randomUUID(),
    },
  ); // iat는 자동으로 들어갑니다.
}
```

---

## 5. 주의 사항

- 반드시 매체사 로그인 세션으로 회원을 확인한 뒤, **그 회원의 `userId`로만** 발급하세요.
- 앱이 보낸 `userId`를 그대로 믿고 발급하면 안 됩니다. 다른 회원으로 기프트샵에 들어갈 수 있습니다.
- JWT를 받지 못했으면 앱에서 `tokenProvider`에 `nil`(iOS) / `null`(Android)을 넘기세요. SDK가 에러 화면과 재시도 버튼을 보여 줍니다.
