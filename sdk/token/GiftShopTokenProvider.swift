import Foundation

/// 매체사 서버가 발급한 기프트샵 입장용 JWT를 넘겨주는 함수. 실패하면 nil을 넘긴다.
public typealias GiftShopTokenProvider = (_ completion: @escaping (String?) -> Void) -> Void
