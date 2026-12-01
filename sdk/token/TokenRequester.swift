import Foundation

final class TokenRequester {
    private let provider: GiftShopTokenProvider
    private let timeoutSeconds: TimeInterval
    private var currentRequestId = 0

    init(provider: @escaping GiftShopTokenProvider, timeoutSeconds: TimeInterval) {
        self.provider = provider
        self.timeoutSeconds = timeoutSeconds
    }

    /// 메인 스레드에서 호출한다.
    func request(completion: @escaping (String?) -> Void) {
        currentRequestId += 1
        let requestId = currentRequestId
        var isFinished = false

        let finish: (String?) -> Void = { [weak self] token in
            guard let self, !isFinished, requestId == self.currentRequestId else { return }
            isFinished = true
            completion(token)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + timeoutSeconds) {
            finish(nil)
        }

        provider { token in
            let validToken = (token?.isEmpty == false) ? token : nil
            DispatchQueue.main.async {
                finish(validToken)
            }
        }
    }
}
