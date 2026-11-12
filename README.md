# MindFlow for iOS

Native SwiftUI rewrite of MindFlow: private, on-device first, synced through
the learner's own iCloud.

- **UI:** SwiftUI with Liquid Glass (iOS 26+)
- **Storage:** SwiftData, synced with CloudKit (private database)
- **AI:** Apple FoundationModels on device; Gemini for full lessons,
  pronunciation and devices without Apple Intelligence

## Setup

1. Open `MindFlow.xcodeproj` in Xcode 26 or newer.
2. Optional, to try cloud AI: `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig`
   and add a Gemini key. This is for development only; release builds go
   through a proxy (see below).
3. In-app purchases run against `Config/MindFlow.storekit` when launched from
   Xcode (set in the scheme), so the paywall can be tested without App Store
   Connect. Debug → StoreKit → Manage Transactions resets purchases.
4. For iCloud sync on a device: in Signing & Capabilities, make sure the
   container `iCloud.com.pedroschwarz.mindflow` exists for the team.

Source files live in `MindFlow/`, a folder-synced group: add files on disk and
Xcode picks them up.

## Tests

`MindFlowTests` (Swift Testing) runs with the app scheme: Product → Test, or
`xcodebuild test -scheme MindFlow -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`.

## How AI requests are routed

`AIRouter` picks the model with explicit rules:

1. New lessons go to Gemini when cloud AI is allowed.
2. Everything else (quick answers, follow-ups, quizzes, explanations) stays
   on device when Apple Intelligence is available and the input fits its
   ~4k-token window.
3. Otherwise Gemini if allowed, else an error asking to enable it.

Every answer shows where it was written.

## Before release

- [ ] Gemini proxy (App Attest + StoreKit transaction check + monthly cap);
      remove the key from the app
- [x] StoreKit 2 subscription (MindFlow Premium) with a free monthly cloud allowance
- [x] Premium products in App Store Connect (IDs in `SubscriptionStore.productIDs`; `Config/MindFlow.storekit` is synced from it)
- [ ] Add terms and privacy policy links to the paywall
- [x] Onboarding (interests), with the profile in `NSUbiquitousKeyValueStore`
- [ ] Custom topics (the Flutter app lets learners make their own)
- [ ] Translations (es, pt-BR) into a String Catalog
- [ ] One-time import of the Flutter app's Drift database
