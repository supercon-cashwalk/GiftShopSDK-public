import Foundation

enum InternalConfig {
    private static let giftShopBaseUrlProd    = "https://giftshop.mysticbox.kr/"
    private static let giftShopBaseUrlStaging = "https://test-giftshop.mysticbox.kr/"
    private static let allowedDomain          = "mysticbox.kr"

    static func giftShopBaseUrl(env: Environment) -> String {
        env == .production ? giftShopBaseUrlProd : giftShopBaseUrlStaging
    }

    static func isAllowedHost(_ host: String) -> Bool {
        host == allowedDomain || host.hasSuffix(".\(allowedDomain)")
    }
}
