# MindFlow for iOS

Native SwiftUI rewrite of MindFlow: private, on-device first, synced through
the learner's own iCloud.

- **UI:** SwiftUI with Liquid Glass (iOS 26+)
- **Storage:** SwiftData, synced with CloudKit (private database)
- **AI:** Apple FoundationModels: on device, and on Private Cloud Compute
  for full lessons, photos and long conversations. No third-party AI.

## Setup

1. Open `MindFlow.xcodeproj` in Xcode 26 or newer.
2. Cloud AI is Apple's Private Cloud Compute (iOS 27, Apple Intelligence
   devices). It needs the managed entitlement
   `com.apple.developer.private-cloud-compute`: request it at
   https://developer.apple.com/private-cloud-compute/, then add it to
   `Config/MindFlow.entitlements`. Without it, cloud requests fail and the
   app works on device only.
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
in the cloud with Premium, never from the free cloud allowance.

## Attachments

A photo (camera or library) or a PDF can go with any question or follow-up,
or alone to start a lesson about it. Its text is read on the device (Vision
for photos, PDFKit for PDFs) and given to the model; Private Cloud Compute
also sees photos themselves, and earlier photos ride along in follow-ups. A
photo with almost no text is a picture only the cloud can see, so that
conversation goes there (from the free allowance without Premium). Photos are scaled to
1600 px JPEG; files are stored with the message (external storage, synced as
CloudKit assets). A lesson started from a file alone is named by the first
answer's heading.

## Paths

A learner names a goal, a level and optionally a topic, and a model plans 3
to 7 lessons (on device, or in the cloud with Premium, through the router). Each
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
on-device voice (free); Say it records 16 kHz WAV and, with Premium, checks
it on the device (`PronunciationCheck`): `SpeechTranscriber` transcribes it in
the practiced language, the words heard are compared in order with the phrase
(90% good, 60% close, otherwise try again; characters for Japanese and
Chinese), and a model writes up to three tips for the words that came out
differently. The recording never leaves the device and is deleted. It catches
wrong or unclear words, not accent on a word that was understood. Free
learners are shown Premium before the microphone is ever requested.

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

`MindFlowEvaluations` (Apple's Evaluations framework, iOS 27) measures what
the models write: lessons, follow-ups, quizzes, path plans, starter
questions and pronunciation tips, each from a small dataset of golden,
edge-case, adversarial and known-failure samples, scored by code checks and
an on-device model judge. Harmful requests have their own tests
(`declinesHarmful…`). Results show under Evaluations in the Report
navigator, and each run's log lists the samples that missed. The Simulator
can't run the models, so they have their own scheme: pick
MindFlowEvaluations with "My Mac (Designed for iPad)" (or a device with
Apple Intelligence) and run one test at a time; each takes 20 seconds
(tips) to about 5 minutes (quizzes). A sample whose model call fails fails
the test rather than dropping out; one the judge refuses to score is logged
as unscored. Thresholds sit just under the scores of three runs in
November–December 2026, so a prompt change that makes things worse fails.

The scheme's Test → Arguments has three switches, all off by default:

- `MINDFLOW_EXTENDED_EVALS` lets the `…Extended` tests run their larger
  datasets (lessons take about 12 minutes).
- `MINDFLOW_EVAL_CLOUD` evaluates Private Cloud Compute instead of the
  on-device model. Each sample counts toward Apple's daily limit, and the
  thresholds were set on device. Turn it on and run
  `PrivateCloudTests` first: it fails if the cloud can't be reached. In
  December 2026 the cloud scored lesson Accuracy 3.5 and Level Fit 3.75,
  and plan Progression 3.9.
- `MINDFLOW_GENERATE_DATASETS` runs `DatasetGenerator`, which prints new
  candidate samples to the log for review. The on-device generator repeats
  itself and mislabels samples, so read them before adding any.

Scores vary between runs of the same prompts: across three runs, quiz
Answer Key ranged 3.1–3.3, lesson Accuracy 3.25–3.5, follow-up Accuracy
3.6–3.9 and plan Progression 3.7–4.0. The small judge also misjudges some
correct quizzes as 1, so read a low score's reason before changing a prompt.

## How AI requests are routed

`AIRouter` picks the model with explicit rules:

1. With Premium, new lessons and path plans go to Private Cloud Compute.
2. Everything else (quick answers, follow-ups, quizzes, explanations) stays
   on device when Apple Intelligence is available and the input fits its
   ~4k-token window.
3. Otherwise Private Cloud Compute: unlimited with Premium (up to Apple's
   daily limit), or from 5 free answers a month.
4. Otherwise an error offering Premium, or asking to turn cloud AI on.

Every answer shows where it was written.

## Before release

- [x] Private Cloud Compute entitlement granted and added to `Config/MindFlow.entitlements`
- [ ] Try Private Cloud Compute on a device with Premium: a photo question, a long lesson, and offline errors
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
