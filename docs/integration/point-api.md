# GiftShop SDK — 포인트 API 연동 가이드 (매체사 서버)

> 최종 수정: 2026-12-23
> 대상: 기프트샵 서버가 호출하는 포인트 API를 만드는 매체사 서버 개발자

JWT 발급 → [jwt.md](./jwt.md)

---

## 1. 개요

기프트샵은 회원 포인트를 직접 보관하지 않습니다. 매체사가 만든 포인트 API 4개를 기프트샵 서버가 호출합니다.

| # | API | 메서드 | 필수 | 기프트샵이 호출하는 때 |
|---|-----|:---:|:---:|------|
| 1 | 잔액 조회 | GET | ✅ | 기프트샵 화면에 잔액을 보여 줄 때, 주문 직전 |
| 2 | 차감 | POST | ✅ | 주문할 때 |
| 3 | 차감 결과 조회 | GET | ✅ | 차감 결과를 알 수 없을 때, 기프트샵 담당자가 취소 대기 건을 확인할 때 |
| 4 | 차감 취소 | POST | ✅ | 차감 결과를 알 수 없을 때, 차감은 성공했지만 주문을 완료하지 못했을 때 |

- API 주소 4개를 Staging용과 Production용으로 각각 기프트샵 담당자에게 전달해 주세요.
- 요청의 `userId`는 [JWT](./jwt.md)에 넣은 `userId`가 그대로 들어갑니다.

### 1-1. 포인트 환율

상품 가격은 원 단위이고, 기프트샵 화면과 포인트 API는 포인트 단위를 씁니다. 원을 포인트로 바꾸는 비율이 포인트 환율입니다.

- 포인트 환율은 **1원당 포인트(1원 = N P)** 입니다. 매체사가 알려 준 값을 기프트샵 담당자가 설정하며, 따로 정하지 않으면 1(1원 = 1P)입니다.
- 결제 포인트 = 상품 판매가(원) × N이며, **소수점 아래는 올립니다.**

| 포인트 환율 | 판매가 | 결제 포인트 |
|------|---:|---:|
| 1원 = 1P | 4,500원 | 4,500P |
| 1원 = 0.1P (10원 = 1P) | 4,500원 | 450P |
| 1원 = 0.3P | 4,511원 | 1,354P (1,353.3을 올림) |

- 기프트샵 화면의 상품 가격과 차감 요청의 `amount`는 모두 이 결제 포인트이며, 항상 정수입니다.
- 환율을 바꾸면 그다음 주문부터 적용됩니다. 이미 차감한 거래의 금액은 바뀌지 않으며, 차감 취소도 원래 차감 금액으로 요청합니다.

---

## 2. 공통 규칙

### 2-1. 요청 헤더

| 헤더 | 필수 | 값 |
|------|:---:|----|
| `Content-Type` | ✅ | `application/json` |
| `Authorization` | ✅ | `Bearer {토큰}` |
| `Idempotency-Key` | ✅ | API별로 정해진 값 (각 API 설명 참고) |
| `X-Gift-Shop-Signature-Version` | ✅ | `v1` |
| `X-Gift-Shop-Signature` | ✅ | `v1={서명}` |
| `X-Gift-Shop-Timestamp` | ✅ | 요청 시각 (ISO 8601, UTC) |
| `X-Gift-Shop-Nonce` | ✅ | 요청마다 새로 만든 UUID |
| `X-Gift-Shop-Body-SHA256` | ✅ | 요청 본문의 SHA-256 (16진수 소문자). GET은 빈 문자열의 해시 |

- Bearer 토큰과 서명 키는 기프트샵 담당자가 전달합니다. 서명 키를 따로 받지 않았다면 Bearer 토큰 값을 서명 키로 씁니다.

> ⚠️ 토큰과 서명 키는 **매체사 서버에만** 보관하세요. 밖으로 새면 누구나 기프트샵인 척 포인트 차감·취소를 요청할 수 있습니다.

### 2-2. 서명 확인

아래 7줄을 줄바꿈(`\n`)으로 이어 붙인 문자열을 서명 키로 HMAC-SHA256 하면, `X-Gift-Shop-Signature`의 `v1=` 뒤 값(16진수 소문자)과 같아야 합니다.

```
v1
{HTTP 메서드, 대문자}
{경로 + 쿼리 문자열, 받은 그대로}
{X-Gift-Shop-Timestamp}
{X-Gift-Shop-Nonce}
{Idempotency-Key}
{X-Gift-Shop-Body-SHA256}
```

**확인 예시 (Node.js)**

```js
import { createHash, createHmac, timingSafeEqual } from 'node:crypto';

// rawBody: 파싱 전 요청 본문 문자열 (GET은 '')
function verifyGiftShopRequest(req, rawBody, secret) {
  const bodyHash = createHash('sha256').update(rawBody).digest('hex');
  if (bodyHash !== req.get('X-Gift-Shop-Body-SHA256').toLowerCase()) return false;

  const payload = [
    'v1',
    req.method.toUpperCase(),
    req.originalUrl,
    req.get('X-Gift-Shop-Timestamp'),
    req.get('X-Gift-Shop-Nonce'),
    req.get('Idempotency-Key'),
    bodyHash,
  ].join('\n');
  const expected = createHmac('sha256', secret).update(payload).digest('hex');
  const received = req.get('X-Gift-Shop-Signature').replace(/^v1=/, '').toLowerCase();

  return expected.length === received.length
    && timingSafeEqual(Buffer.from(expected), Buffer.from(received));
}
```

- 서명 확인이 끝나면 `Idempotency-Key`가 각 API 설명에 적힌 값과 같은지도 확인하세요.
- 권장: 타임스탬프가 5분 넘게 차이 나거나 이미 받은 Nonce면 거절하세요.

### 2-3. 응답 규칙

처리 결과는 성공이든 실패든 **HTTP 200**으로 응답하고, JSON의 `success` 필드로 구분합니다.

**실패 응답 (모든 API 공통)**

```json
{ "success": false, "code": "USER_NOT_FOUND", "message": "사용자를 찾을 수 없습니다." }
```

**응답 시간**

| API | 응답 시간 |
|-----|------|
| 잔액 조회, 차감 | 5초 이내 |
| 차감 결과 조회, 차감 취소 | 3초 이내 |

**결과를 알 수 없는 경우**

아래 경우 기프트샵은 처리 결과를 알 수 없는 것으로 봅니다.

- HTTP 200번대(2xx)가 아닌 응답
- 응답 시간 초과
- JSON이 아니거나 `success` 필드가 없는 응답

> 차감 API의 결과를 알 수 없으면, 기프트샵은 차감 결과 조회 API와 차감 취소 API를 호출합니다([7장](#7-기프트샵-주문-처리-흐름-참고)).

---

## 3. 잔액 조회 API

회원의 현재 포인트 잔액을 돌려줍니다.

```
GET {잔액 조회 주소}?campaignId=1234&requestId=5c0e7a1f-...&userId=user-12345
```

| 파라미터 | 타입 | 필수 | 설명 |
|----------|------|:---:|------|
| `campaignId` | number | ✅ | 캠페인 번호 |
| `requestId` | string | ✅ | 조회 요청 ID (요청마다 새 값) |
| `userId` | string | ✅ | 매체사 회원 식별자 |

| 항목 | 내용 |
|------|------|
| `Idempotency-Key` | `requestId`와 같은 값 |
| 쿼리 순서 | 파라미터 이름 순서 |

**성공 응답**

```json
{ "success": true, "balance": 120000, "currency": "POINT" }
```

| 필드 | 필수 | 설명 |
|------|:---:|------|
| `balance` | ✅ | 현재 잔액 (숫자). 없거나 숫자가 아니면 조회 실패로 봅니다 |
| `currency` | | 포인트 단위. 없으면 `POINT` |

> 기프트샵은 주문 직전에도 잔액을 조회합니다. 잔액이 결제 포인트보다 적거나 조회에 실패하면 주문을 받지 않습니다.

---

## 4. 차감 API

주문한 상품의 결제 포인트([1-1. 포인트 환율](#1-1-포인트-환율))만큼 회원 포인트를 차감합니다.

```
POST {차감 주소}
```

```json
{
  "campaignId": 1234,
  "orderId": "9b1d3c2e-...",
  "transactionId": "9b1d3c2e-...:point-deduct",
  "userId": "user-12345",
  "amount": 5000,
  "productId": "G0001",
  "productName": "아메리카노 T",
  "requestedAt": "2026-11-25T03:00:00.000Z"
}
```

| 필드 | 타입 | 필수 | 설명 |
|------|------|:---:|------|
| `campaignId` | number | ✅ | 캠페인 번호 |
| `orderId` | string | ✅ | 기프트샵 주문 ID |
| `transactionId` | string | ✅ | 차감 거래 ID. 주문마다 하나 |
| `userId` | string | ✅ | 매체사 회원 식별자 |
| `amount` | number | ✅ | 차감할 포인트. 결제 포인트이며 항상 정수 |
| `productId` | string | ✅ | 상품 ID |
| `productName` | string | ✅ | 상품명 |
| `requestedAt` | string | ✅ | 요청 시각 (ISO 8601) |

| 항목 | 내용 |
|------|------|
| `Idempotency-Key` | `transactionId`와 같은 값 |

**성공 응답**

```json
{ "success": true, "externalTransactionId": "POINT-TX-...", "balance": 115000 }
```

| 필드 | 필수 | 설명 |
|------|:---:|------|
| `externalTransactionId` | 권장 | 매체사 쪽 거래 번호 |
| `balance` | | 차감 후 잔액 |

**실패 코드 예시**

| code | 상황 |
|------|------|
| `INSUFFICIENT_BALANCE` | 잔액 부족 |
| `USER_NOT_FOUND` | 회원 없음 |
| `INVALID_AMOUNT` | 금액 오류 |
| `TRANSACTION_CANCELED` | 이미 취소된 거래 ([6장](#6-차감-취소-api) 규칙 3) |

**지켜야 할 규칙**

- 같은 `transactionId`의 차감은 한 번만 처리하세요. 같은 요청이 다시 오면 처음 결과를 그대로 돌려주세요.
- 취소된 `transactionId`로 차감 요청이 오면 차감하지 말고 `TRANSACTION_CANCELED`로 실패 응답하세요.

> 실패로 응답하면 기프트샵은 발급한 쿠폰을 취소하고 주문을 실패로 처리합니다.

---

## 5. 차감 결과 조회 API

차감 거래가 지금 어떤 상태인지 돌려줍니다.

```
GET {차감 결과 조회 주소}?campaignId=1234&transactionId=9b1d3c2e-...%3Apoint-deduct&userId=user-12345
```

| 파라미터 | 타입 | 필수 | 설명 |
|----------|------|:---:|------|
| `campaignId` | number | ✅ | 캠페인 번호 |
| `transactionId` | string | ✅ | 조회할 차감 거래 ID |
| `userId` | string | ✅ | 매체사 회원 식별자 |

| 항목 | 내용 |
|------|------|
| `Idempotency-Key` | `transactionId`와 같은 값 (인코딩 전 값) |
| 쿼리 순서 | 파라미터 이름 순서 |
| 쿼리 인코딩 | 값은 URL 인코딩되어 붙습니다 (예: `:` → `%3A`) |

**성공 응답**

```json
{
  "success": true,
  "transactionId": "9b1d3c2e-...:point-deduct",
  "status": "DEDUCTED",
  "amount": 5000,
  "externalTransactionId": "POINT-TX-..."
}
```

| 필드 | 필수 | 설명 |
|------|:---:|------|
| `transactionId` | ✅ | 조회한 차감 거래 ID |
| `status` | ✅ | 아래 표 참고 |
| `amount` | | 차감 금액. 차감 기록이 있을 때만 |
| `externalTransactionId` | | 매체사 쪽 거래 번호. 차감 기록이 있을 때만 |

| status | 뜻 |
|--------|----|
| `DEDUCTED` | 차감됨 (취소 안 됨) |
| `NOT_DEDUCTED` | 차감 요청을 받지 못했거나, 받았지만 실패로 처리함 |
| `CANCELED` | 취소됨 (차감 후 환급했거나, 차감 전에 취소를 기록함) |

> 차감 결과를 알 수 없어서 조회한 경우, 기프트샵은 조회 결과와 관계없이 이어서 차감 취소 API를 호출합니다.

---

## 6. 차감 취소 API

차감 거래를 취소합니다. 차감돼 있으면 포인트를 돌려주고, 차감 전이면 이후 차감을 막습니다.

```
POST {차감 취소 주소}
```

```json
{
  "campaignId": 1234,
  "orderId": "9b1d3c2e-...",
  "transactionId": "9b1d3c2e-...:point-deduct",
  "cancelTransactionId": "9b1d3c2e-...:point-cancel",
  "userId": "user-12345",
  "amount": 5000,
  "reason": "DEDUCT_RESULT_UNKNOWN",
  "requestedAt": "2026-11-25T03:00:08.000Z"
}
```

| 필드 | 타입 | 필수 | 설명 |
|------|------|:---:|------|
| `campaignId` | number | ✅ | 캠페인 번호 |
| `orderId` | string | ✅ | 기프트샵 주문 ID |
| `transactionId` | string | ✅ | 취소할 차감 거래 ID ([4장](#4-차감-api)의 `transactionId`) |
| `cancelTransactionId` | string | ✅ | 취소 요청 ID. 주문마다 하나이고, 다시 시도해도 같은 값 |
| `userId` | string | ✅ | 매체사 회원 식별자 |
| `amount` | number | ✅ | 원래 차감 요청 금액 |
| `reason` | string | ✅ | 취소 사유. 현재는 `DEDUCT_RESULT_UNKNOWN`(차감 결과를 알 수 없음)만 사용하며, 차감 후 주문을 완료하지 못한 경우에도 이 값을 보냅니다. 사유가 추가될 수 있으니 모르는 값이 와도 취소를 처리해 주세요 |
| `requestedAt` | string | ✅ | 요청 시각 (ISO 8601) |

| 항목 | 내용 |
|------|------|
| `Idempotency-Key` | `cancelTransactionId`와 같은 값 |
| 부분 취소 | 없음 (항상 전액 취소) |

**성공 응답**

```json
{
  "success": true,
  "transactionId": "9b1d3c2e-...:point-deduct",
  "status": "CANCELED",
  "refunded": true,
  "refundedAmount": 5000,
  "balance": 120000
}
```

| 필드 | 필수 | 설명 |
|------|:---:|------|
| `transactionId` | ✅ | 취소한 차감 거래 ID |
| `status` | ✅ | 항상 `CANCELED` |
| `refunded` | ✅ | 차감돼 있어서 환급했으면 `true`, 차감 기록이 없었으면 `false` |
| `refundedAmount` | ✅ | 환급한 포인트. 환급하지 않았으면 `0` |
| `balance` | | 취소 후 잔액 |

**반드시 지켜야 할 규칙 3가지**

1. **같은 거래의 취소는 한 번만 처리하세요.** 같은 `transactionId`로 취소가 다시 오면 처음 결과를 그대로 돌려주세요. 두 번 환급하면 안 됩니다.
2. **차감하지 않은 거래도 취소로 기록하세요.** 차감 기록이 없거나 실패한 거래에 취소가 오면 성공(`refunded: false`)으로 응답하고, 그 `transactionId`를 "취소됨"으로 남기세요.
3. **취소된 거래의 차감은 거절하세요.** "취소됨"으로 남긴 `transactionId`로 나중에 차감 요청이 오면 `TRANSACTION_CANCELED`로 실패 응답하세요.

> ⚠️ 규칙 2·3이 필요한 이유: 기프트샵이 차감 응답을 못 받은 경우, 차감 요청이 네트워크 지연으로 취소보다 늦게 도착할 수 있습니다. 취소를 먼저 기록해 두면 늦게 온 차감을 막아 회원 포인트가 빠져나가지 않습니다.

**취소 요청이 오는 때**

- 차감 결과를 알 수 없으면 주문 처리 중에 바로 취소를 요청합니다. 취소가 실패하면(실패 응답, 시간 초과 등) 한 번 더 요청합니다.
- 그래도 처리되지 않은 건과 차감은 성공했지만 주문을 완료하지 못한 건은 기프트샵 담당자가 확인한 뒤 요청합니다.

> ⚠️ 그래서 **시간이 지난 뒤에도** 취소가 올 수 있고, **성공으로 응답했던 차감에도** 취소가 올 수 있습니다. 거절하지 말고 규칙 1에 따라 한 번만 환급해 주세요.

---

## 7. 기프트샵 주문 처리 흐름 (참고)

```
주문 요청
 └─ 잔액 조회 ── 부족 또는 조회 실패 → 주문 거절 (쿠폰 발급 안 함)
     └─ 쿠폰 발급
         └─ 포인트 차감
             ├─ 성공 응답          → 쿠폰 지급
             │    └─ 주문 완료 실패 → 쿠폰 취소, 주문 실패, 나중에 차감 취소
             ├─ 실패 응답          → 쿠폰 취소, 주문 실패
             └─ 결과를 알 수 없음  → 쿠폰 취소, 주문 실패
                                     → 차감 결과 조회
                                     → 차감 취소 (조회 결과와 관계없이 항상)
```

- 차감 결과를 알 수 없을 때 기프트샵은 차감을 다시 요청하지 않습니다.
- 회원에게는 주문 실패로 안내하고, 차감됐던 포인트는 차감 취소로 돌려줍니다.
- 차감 후 주문을 완료하지 못한 경우에는 회원에게 "사용한 포인트는 확인 후 돌려드립니다"로 안내합니다.
