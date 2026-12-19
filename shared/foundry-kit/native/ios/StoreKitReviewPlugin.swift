import Foundation
import StoreKit
import UIKit

/// Minimal zero-dependency StoreKit review invoker for Godot 4.7.2 iOS exports.
/// Exposed to GDScript as singleton "StoreKitReview" with method `request_review()`.
/// Eligibility, cooldown (120 days), and once-per-version gating live in `review_gate.gd`.
@objc public final class StoreKitReviewPlugin: NSObject {
    @objc public static let shared = StoreKitReviewPlugin()

    @objc public func request_review() {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) else {
                return
            }
            if #available(iOS 16.0, *) {
                AppStore.requestReview(in: scene)
            } else {
                SKStoreReviewController.requestReview(in: scene)
            }
        }
    }
}
