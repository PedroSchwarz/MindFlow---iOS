import FirebaseAppCheck
import FirebaseCore

enum Firebase {
    /// Sets up App Check, then Firebase. Call once, before anything uses AI.
    static func configure() {
        AppCheck.setAppCheckProviderFactory(AppCheckProviderFactory())
        FirebaseApp.configure()
    }
}
