import FirebaseAppCheck
import FirebaseCore

/// Proves requests to Firebase AI Logic come from this app, so its Gemini
/// access can't be used from anywhere else.
///
/// Release builds use App Attest. Debug builds (and the simulator, where App
/// Attest doesn't exist) use the debug provider: on first run it logs a token
/// to register in the Firebase console under App Check → Manage debug tokens.
final class AppCheckProviderFactory: NSObject, FirebaseAppCheck.AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
        #if DEBUG || targetEnvironment(simulator)
        AppCheckDebugProvider(app: app)
        #else
        AppAttestProvider(app: app)
        #endif
    }
}

enum Firebase {
    /// Sets up App Check, then Firebase. Call once, before anything uses AI.
    static func configure() {
        AppCheck.setAppCheckProviderFactory(AppCheckProviderFactory())
        FirebaseApp.configure()
    }
}
