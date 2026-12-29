import Foundation
import LocalAuthentication
import Observation

/// Face ID / Touch ID / passcode lock. Asks on launch and after more than a minute in the background.
@Observable
final class BiometricLock {
    var isLocked = true
    var isAuthenticating = false
    private var backgroundedAt: Date?

    static var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Cihaz parolası"
        }
    }

    static var biometryIcon: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        default: return "lock.fill"
        }
    }

    func authenticate() {
        guard !isAuthenticating else { return }
        let context = LAContext()
        var error: NSError?
        // deviceOwnerAuthentication falls back to the passcode when biometrics fail.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            isLocked = false
            return
        }
        isAuthenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Harcamalarını görmek için kilidi aç") { success, _ in
            DispatchQueue.main.async {
                self.isAuthenticating = false
                if success { self.isLocked = false }
            }
        }
    }

    func didEnterBackground() {
        backgroundedAt = .now
    }

    func didBecomeActive(lockEnabled: Bool) {
        guard lockEnabled, let backgroundedAt else { return }
        if Date().timeIntervalSince(backgroundedAt) > 60 {
            isLocked = true
        }
        self.backgroundedAt = nil
    }
}
