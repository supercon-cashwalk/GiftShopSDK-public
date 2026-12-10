import UIKit

public final class GiftShopSDK {

    private static var config = GiftShopSDKConfig()

    private init() {}

    public static func initialize(config: GiftShopSDKConfig) {
        self.config = config
    }

    /// Activity 방식 — 전체 화면으로 present
    public static func launch(
        from viewController: UIViewController,
        senderPhone: String = "",
        tokenProvider: @escaping GiftShopTokenProvider
    ) {
        let vc = GiftShopWebViewController.create(
            senderPhone: senderPhone,
            tokenProvider: tokenProvider,
            config: config,
            canExitToApp: true
        )
        vc.modalPresentationStyle = .fullScreen
        viewController.present(vc, animated: true)
    }

    /// Fragment 방식 — 반환된 VC를 addChild()로 임베드
    public static func createViewController(
        senderPhone: String = "",
        tokenProvider: @escaping GiftShopTokenProvider
    ) -> GiftShopWebViewController {
        GiftShopWebViewController.create(
            senderPhone: senderPhone,
            tokenProvider: tokenProvider,
            config: config
        )
    }
}
