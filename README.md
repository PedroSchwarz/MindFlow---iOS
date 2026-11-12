# MindFlow for iOS

Native SwiftUI rewrite of MindFlow: private, on-device first, synced through
the learner's own iCloud.

- **UI:** SwiftUI with Liquid Glass (iOS 26+)
- **Storage:** SwiftData, synced with CloudKit (private database)
- **AI:** Apple FoundationModels on device; Gemini for full lessons,
  pronunciation and devices without Apple Intelligence

## Setup

1. Open `MindFlow.xcodeproj` in Xcode 26 or newer.
2. Cloud AI goes through Firebase AI Logic (project `mindflow-faa0f`, config in
   `MindFlow/GoogleService-Info.plist`). Debug builds use App Check's debug
   provider: on first run, copy the debug token from the Xcode console into
   Firebase → App Check → Manage debug tokens. Release builds use App Attest.
3. In-app purchases run against `Config/MindFlow.storekit` when launched from
   Xcode (set in the scheme), so the paywall can be tested without App Store
   Connect. Debug → StoreKit → Manage Transactions resets purchases.
4. For iCloud sync on a device: in Signing & Capabilities, make sure the
   container `iCloud.com.pedroschwarz.mindflow` exists for the team.

Source files live in `MindFlow/`, a folder-synced group: add files on disk and
Xcode picks them up.

Debug launch arguments (Scheme → Run → Arguments):

- `-Tab review` opens on a tab (`home`, `paths`, `review`, `library`, `search`).
- `-ShowSettings YES` opens Settings from Home, `-ShowProgress YES` the Progress sheet.
- `-ShowNewPath YES` opens the new path sheet, `-OpenFirstPath YES` the newest path (with `-Tab paths`).
- `-OnboardingStep name` or `-OnboardingStep interests` opens onboarding on a step.
- `-SeedReviewCards YES` adds three due cards when Review is empty.
- `-ShowAllCards YES` opens the list of every card (with `-Tab review`).
- `-SeedPath YES` adds a four-step path, first step passed, when Paths is empty.
- `-SeedLessons YES` adds five lessons from the past two weeks when there are none.
- `-SeedActivity YES` adds a few days of sample quizzes (once) when Progress opens.

## Topics

Seven built-in topics, plus the learner's own: a name, an SF Symbol and one of
eight colors, made from the "New topic" card wherever interests are picked
(onboarding, Settings) and edited or deleted with a long press. They live in
the profile, so they sync through iCloud key-value storage with the
interests; `TopicCatalog` makes them visible to `Topic.find` everywhere. Four
starter questions for Home are written when one is made: on device, or
Gemini with Premium, never from the free cloud allowance.

## Attachments

A photo (camera or library) or a PDF can go with any question or follow-up,
or alone to start a lesson about it. Its text is read on the device (Vision
for photos, PDFKit for PDFs) and given to the on-device model; Gemini also
gets the file itself, and earlier files ride along in follow-ups. A photo with
almost no text is a picture only Gemini can see, so that conversation goes to
Gemini (from the free allowance without Premium). Photos are scaled to
1600 px JPEG; files are stored with the message (external storage, synced as
CloudKit assets). A lesson started from a file alone is named by the first
answer's heading.

## Paths

A learner names a goal, a level and optionally a topic, and a model plans 3
to 7 lessons (on device, or Gemini with Premium, through the router). Each
step's lesson is told where it sits in the path and what earlier steps
covered. A quiz scoring 70% or more passes the step and unlocks the next; a
passed step stays passed. Deleting a path keeps its lessons in the Library;
deleting a step's lesson keeps the step passed, and the step can be taken
again.

## Progress

The streak chip on Home opens Progress: the streak, a daily goal (5, 10 or 20
actions; questions, quizzes and card reviews each count) over the last 7 days,
totals, and lessons by topic. Finished quizzes and card reviews are logged
(`QuizResult`, `ReviewLog`) so progress outlives deleted lessons and cards.
A level is suggested from the latest lesson quizzes, like the Flutter app:
two or more at 85% step up (unless review cards keep slipping), under 50%
step down; it can be applied to new lessons in one tap.

## Reminders

Off until the learner turns them on in Settings, or accepts the one-time offer
after a quiz (which asks for notification permission). Then a local
notification fires at the chosen time (7 PM by default) on days when cards are
due, counting all of them. The pending notifications are planned again for the
next 7 days whenever a card's due date changes, so a reminder never announces
cards already reviewed. Tapping one opens Review.

## Speaking

A path can practice speaking a language: picked when it's created, detected
by the planner from the goal, or changed later from the path's menu. Its
lessons write each phrase to hear or say as `[phrase](speak:)`, shown as a
tappable phrase. Tapping one opens a practice sheet: Listen uses the
on-device voice (free); Say it records 16 kHz WAV, and with Premium Gemini
rates it (good, close, try again) with what it heard and up to three tips.
The recording is sent once and deleted. Free learners are shown Premium
before the microphone is ever requested.

## Review

Every finished quiz turns its questions into cards: missed ones are due right
away, right ones come back tomorrow. Grading a card (Again, Hard, Good, Easy)
schedules it with SM-2, the same rules as the Flutter app; Again brings it
back in ten minutes. Cards are kept when their conversation is deleted.

## iPad

The tab bar becomes a sidebar (`.sidebarAdaptable`). Scroll content stays in a
centered, readable column (`readableWidth()`, built on content margins, so
nothing changes on iPhone), and bottom bars match it (`readableBar()`). Home
shows six starters in rows of three. Copy says "device", not "iPhone".

## Localization

English, Spanish and Brazilian Portuguese, with the Flutter app's wording, in
String Catalogs (`MindFlow/Localizable.xcstrings`, `InfoPlist.xcstrings`).
Counts use automatic grammar agreement (`^[%lld card](inflect: true)`). Models
answer in the language of the question, so prompts stay in English. After
adding UI strings, export with `xcodebuild -exportLocalizations -scheme
MindFlow -exportLanguage es -exportLanguage pt-BR`, translate the new units and
import them back, or fill them in Xcode's catalog editor.

## Tests

`MindFlowTests` (Swift Testing) runs with the app scheme: Product → Test, or
`xcodebuild test -scheme MindFlow -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`.

## How AI requests are routed

`AIRouter` picks the model with explicit rules:

1. With Premium, new lessons go to Gemini.
2. Everything else (quick answers, follow-ups, quizzes, explanations) stays
   on device when Apple Intelligence is available and the input fits its
   ~4k-token window.
3. Otherwise Gemini: unlimited with Premium, or from 5 free answers a month.
4. Otherwise an error offering Premium, or asking to turn cloud AI on.

Every answer shows where it was written.

## Before release

- [x] Gemini through Firebase AI Logic with App Check (no key in the app)
- [ ] Enforce App Check for AI Logic in the Firebase console
- [ ] Optional: a proxy that checks the StoreKit transaction, so Premium and the free allowance are enforced server-side
- [x] StoreKit 2 subscription (MindFlow Premium) with a free monthly cloud allowance
- [x] Premium products in App Store Connect (IDs in `SubscriptionStore.productIDs`; `Config/MindFlow.storekit` is synced from it)
- [x] Add terms and privacy policy links to the paywall (support, privacy and
  terms pages live at https://mindflow-faa0f.web.app, from the
  `~/Development/Projects/Web/MindFlow - Support` project: `firebase deploy
  --only hosting`)
- [ ] In App Store Connect, set the Support URL to https://mindflow-faa0f.web.app
  and the Privacy Policy URL to https://mindflow-faa0f.web.app/privacy
- [x] Onboarding (interests), with the profile in `NSUbiquitousKeyValueStore`
- [x] Custom topics (the Flutter app lets learners make their own)
- [x] Translations (es, pt-BR) into a String Catalog
