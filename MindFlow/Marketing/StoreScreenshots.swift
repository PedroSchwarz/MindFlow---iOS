#if DEBUG
import SwiftData
import SwiftUI

// App Store screenshots, made from the app's real screens with sample data.
// Each page is drawn for one of the sizes App Store Connect asks for (see
// `StoreDevice`), around the app screen in that device's frame. The
// previews below are for designing; launch with `-StoreExport YES` to
// write every page in every size (see `StoreExport`).

/// The devices App Store Connect takes screenshots for.
enum StoreDevice: String, CaseIterable {
    /// 6.9" iPhone: 1320 × 2868.
    case iPhone
    /// 6.3" iPhone ("medium display"): 1206 × 2622.
    case iPhoneMedium
    /// iPhone Duo, folded: 1398 × 2034.
    case duoFolded
    /// iPhone Duo, unfolded: 2007 × 2853.
    case duoUnfolded
    /// 13" iPad: 2064 × 2752.
    case iPad

    /// The page in points; also the depicted device's screen.
    var size: CGSize {
        switch self {
        case .iPhone: CGSize(width: 440, height: 956)
        case .iPhoneMedium: CGSize(width: 402, height: 874)
        case .duoFolded: CGSize(width: 466, height: 678)
        case .duoUnfolded: CGSize(width: 669, height: 951)
        case .iPad: CGSize(width: 1032, height: 1376)
        }
    }

    var scale: CGFloat { self == .iPad ? 2 : 3 }

    /// iPhones with a Dynamic Island, where the callouts sit.
    var hasIsland: Bool { self == .iPhone || self == .iPhoneMedium }

    var folder: String {
        switch self {
        case .iPhone: "iPhone 6.9"
        case .iPhoneMedium: "iPhone 6.3"
        case .duoFolded: "iPhone Duo folded"
        case .duoUnfolded: "iPhone Duo unfolded"
        case .iPad: "iPad 13"
        }
    }

    var sizeClass: UserInterfaceSizeClass {
        switch self {
        case .iPhone, .iPhoneMedium, .duoFolded: .compact
        case .duoUnfolded, .iPad: .regular
        }
    }

    /// The screen's corner radius, as in the simulator's screen masks.
    var cornerRadius: CGFloat {
        switch self {
        case .iPhone, .iPhoneMedium: 62
        case .duoFolded: 59
        case .duoUnfolded: 56
        case .iPad: 20
        }
    }

    /// Each corner of the screen. Folded, the iPhone Duo's screen has
    /// tight corners along the spine, on the left.
    var cornerRadii: RectangleCornerRadii {
        if self == .duoFolded {
            return RectangleCornerRadii(topLeading: 8, bottomLeading: 8, bottomTrailing: 59, topTrailing: 59)
        }
        return RectangleCornerRadii(topLeading: cornerRadius, bottomLeading: cornerRadius, bottomTrailing: cornerRadius, topTrailing: cornerRadius)
    }

    /// Folded, the iPhone Duo's camera is a cutout in the top right corner,
    /// with the time and icons in a column under it. The app fills the
    /// screen and keeps its content clear of that column.
    var hasSideStatus: Bool { self == .duoFolded }

    var bezel: CGFloat {
        switch self {
        case .iPhone, .iPhoneMedium: 12
        case .duoFolded, .duoUnfolded: 12
        case .iPad: 22
        }
    }

    var statusBarHeight: CGFloat {
        switch self {
        case .iPhone, .iPhoneMedium: 62
        case .duoFolded, .duoUnfolded: 40
        case .iPad: 32
        }
    }

    /// Text on the page grows with it, from the iPhone's.
    var unit: CGFloat { min(size.width / 440, size.height / 956) }
}

extension EnvironmentValues {
    @Entry var storeDevice = StoreDevice.iPhone
    /// The app screen drawn on its own, by the system, on a folded iPhone
    /// Duo: with the tab bar and toolbars in its vertical bar.
    @Entry var storeScreenSnapshot: UIImage? = nil
}

/// One App Store page: a headline over the brand gradient and the screen
/// in the device's frame.
struct StoreShot<Screen: View>: View {
    let headline: LocalizedStringKey
    let subheadline: LocalizedStringKey
    var callout: Callout?
    /// Behind the status bar and home indicator: the screen's own color.
    var screenBackground: Color = .canvas
    @ViewBuilder let screen: Screen

    @Environment(\.storeDevice) private var device

    /// A pill that floats over the phone's edge, pointing out what's on
    /// screen. Only on iPhone: elsewhere the screen is laid out differently.
    struct Callout {
        let symbol: String
        let text: LocalizedStringKey
        var color: Color = .accentColor
        var edge: HorizontalEdge = .leading
        /// Its top, in points of the iPhone screen.
        var y: CGFloat
    }

    var body: some View {
        let unit = device.unit
        VStack(spacing: 24 * unit) {
            VStack(spacing: 10 * unit) {
                Text(headline)
                    .font(.system(size: 42 * unit, weight: .heavy, design: .rounded))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subheadline)
                    .font(.system(size: 19 * unit, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 400 * unit)
                    .padding(.horizontal, 28 * unit)
            }
            .foregroundStyle(.white)
            .padding(.top, 52 * unit)

            GeometryReader { space in
                let outer = CGSize(
                    width: device.size.width + device.bezel * 2,
                    height: device.size.height + device.bezel * 2
                )
                let scale = min(space.size.height / outer.height, space.size.width * 0.86 / outer.width)
                DeviceFrame(device: device, background: screenBackground) {
                    screen
                }
                .scaleEffect(scale, anchor: .top)
                .frame(width: outer.width * scale, height: outer.height * scale, alignment: .top)
                .overlay(alignment: callout?.edge == .trailing ? .topTrailing : .topLeading) {
                    if let callout, device.hasIsland {
                        CalloutPill(callout: callout)
                            .offset(x: callout.edge == .trailing ? 22 : -22, y: (callout.y + device.bezel) * scale)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 16 * unit)
        }
        .frame(width: device.size.width, height: device.size.height, alignment: .top)
        .background { StoreBackground() }
        .clipped()
        .environment(\.colorScheme, .light)
    }
}

/// The device at full size: the app screen with a status bar and home
/// indicator, under a black frame with a screen-shaped hole. The frame is
/// drawn on top, so nothing the screen draws shows past its corners.
private struct DeviceFrame<Screen: View>: View {
    let device: StoreDevice
    let background: Color
    @ViewBuilder let screen: Screen

    @Environment(\.storeScreenSnapshot) private var snapshot

    var body: some View {
        let outer = device.cornerRadii.grown(by: device.bezel)
        content
            .frame(width: device.size.width, height: device.size.height)
            .background(background)
            .padding(device.bezel)
            .overlay {
                Bezel(radii: device.cornerRadii, width: device.bezel)
                    .fill(.black, style: FillStyle(eoFill: true))
            }
            .overlay(alignment: .top) { camera }
            .overlay {
                UnevenRoundedRectangle(cornerRadii: outer, style: .continuous)
                    .strokeBorder(.white.opacity(0.3), lineWidth: 2)
            }
            .clipShape(UnevenRoundedRectangle(cornerRadii: outer, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 30, y: 18)
    }

    /// The screen between a status bar and the home indicator, or, on the
    /// folded Duo, filling the screen beside the status column.
    @ViewBuilder private var content: some View {
        if device.hasSideStatus, let snapshot {
            Image(uiImage: snapshot)
                .resizable()
                .overlay(alignment: .topTrailing) { SideStatus() }
        } else if device.hasSideStatus {
            SafeAreaHost(insets: UIEdgeInsets(top: 20, left: 0, bottom: 16, right: 64)) {
                screen
                    .environment(\.horizontalSizeClass, device.sizeClass)
            }
            .overlay(alignment: .topTrailing) { SideStatus() }
        } else {
            VStack(spacing: 0) {
                StatusBar(device: device)
                screen
                    .environment(\.horizontalSizeClass, device.sizeClass)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Capsule()
                    .fill(.black)
                    .frame(width: device == .iPad ? 300 : 140, height: 5)
                    .frame(height: 22)
            }
        }
    }

    /// The Dynamic Island on iPhone; a lens in the frame elsewhere. The
    /// folded Duo's camera is in its status column.
    @ViewBuilder private var camera: some View {
        if device.hasSideStatus {
            EmptyView()
        } else if device.hasIsland {
            Capsule()
                .fill(.black)
                .frame(width: 126, height: 37)
                .padding(.top, device.bezel + 11)
        } else {
            Circle()
                .fill(Color(white: 0.12))
                .frame(width: 8, height: 8)
                .padding(.top, (device.bezel - 8) / 2)
        }
    }
}

/// A rounded frame of `width` around a screen with `radii` corners;
/// filled even-odd, the screen is a hole.
private nonisolated struct Bezel: Shape {
    let radii: RectangleCornerRadii
    let width: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addPath(UnevenRoundedRectangle(cornerRadii: radii.grown(by: width), style: .continuous).path(in: rect))
        path.addPath(UnevenRoundedRectangle(cornerRadii: radii, style: .continuous).path(in: rect.insetBy(dx: width, dy: width)))
        return path
    }
}

private extension RectangleCornerRadii {
    /// The radii of a shape `amount` larger all round.
    nonisolated func grown(by amount: CGFloat) -> RectangleCornerRadii {
        RectangleCornerRadii(
            topLeading: topLeading + amount,
            bottomLeading: bottomLeading + amount,
            bottomTrailing: bottomTrailing + amount,
            topTrailing: topTrailing + amount
        )
    }
}

/// The folded iPhone Duo's camera cutout in the top right corner, with
/// the time and icons stacked under it, as the device shows them.
private struct SideStatus: View {
    var body: some View {
        VStack(spacing: 8) {
            Circle()
                .fill(.black)
                .frame(width: 37, height: 37)
            Text("9:41")
                .font(.system(size: 15, weight: .semibold))
                .padding(.top, 4)
            Image(systemName: "wifi")
                .font(.system(size: 15, weight: .semibold))
            Image(systemName: "battery.100percent")
                .font(.system(size: 19))
        }
        .foregroundStyle(.black)
        .frame(width: 60)
        // The cutout's center sits 49 points from the right and 48 down.
        .padding(.top, 29.5)
        .padding(.trailing, 19)
        .allowsHitTesting(false)
    }
}

/// Shows `content` in its own hosting controller with a UIKit safe area of
/// `insets`, so navigation bars and toolbars keep clear of it too, as they
/// do of the folded Duo's status column. The page's environment (its
/// sample data) is passed along.
private struct SafeAreaHost<Content: View>: UIViewControllerRepresentable {
    let insets: UIEdgeInsets
    @ViewBuilder let content: Content

    func makeUIViewController(context: Context) -> UIHostingController<AnyView> {
        let controller = UIHostingController(rootView: hosted(context))
        controller.additionalSafeAreaInsets = insets
        controller.view.backgroundColor = .clear
        return controller
    }

    func updateUIViewController(_ controller: UIHostingController<AnyView>, context: Context) {
        controller.rootView = hosted(context)
        controller.additionalSafeAreaInsets = insets
    }

    private func hosted(_ context: Context) -> AnyView {
        AnyView(content.environment(\.self, context.environment))
    }
}

/// The accent color, deepening toward the bottom, with soft light behind
/// the headline.
private struct StoreBackground: View {
    var body: some View {
        GeometryReader { space in
            let width = space.size.width
            LinearGradient(
                colors: [Color.accentColor.mix(with: .white, by: 0.12), Color.accentColor.mix(with: .black, by: 0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay(alignment: .topTrailing) {
                Circle()
                    .fill(.white.opacity(0.18))
                    .frame(width: width * 0.73)
                    .blur(radius: width * 0.16)
                    .offset(x: width * 0.25, y: -width * 0.2)
            }
            .overlay(alignment: .leading) {
                Circle()
                    .fill(Color.pink.opacity(0.35))
                    .frame(width: width * 0.68)
                    .blur(radius: width * 0.2)
                    .offset(x: -width * 0.34, y: width * 0.27)
            }
        }
    }
}

private struct CalloutPill<Screen: View>: View {
    let callout: StoreShot<Screen>.Callout

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: callout.symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(callout.color, in: .circle)
            Text(callout.text)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
        }
        .padding(.leading, 8)
        .padding(.trailing, 18)
        .padding(.vertical, 8)
        .background(.white, in: .capsule)
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
    }
}

/// 9:41, like Apple's own screenshots. On iPhone the time and icons sit
/// either side of the Dynamic Island, centered on it.
private struct StatusBar: View {
    let device: StoreDevice

    var body: some View {
        let isPhone = device.hasIsland
        HStack(spacing: 0) {
            Text(device == .iPad ? "9:41  Tue Jan 9" : "9:41")
                .font(.system(size: isPhone ? 17 : 15, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: isPhone ? .center : .leading)
            if isPhone {
                // The Dynamic Island, drawn by the frame.
                Color.clear.frame(width: 126)
            } else {
                Spacer()
            }
            HStack(spacing: 6) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100percent")
                    .font(.system(size: isPhone ? 22 : 19))
            }
            .font(.system(size: isPhone ? 15 : 13, weight: .semibold))
            .frame(maxWidth: .infinity, alignment: isPhone ? .center : .trailing)
        }
        .foregroundStyle(.black)
        .padding(.horizontal, isPhone ? 10 : 24)
        // Centered on the island (11 points down, 37 tall), or on the bar.
        .frame(height: isPhone ? 37 : device.statusBarHeight)
        .padding(.top, isPhone ? 11 : 0)
        .frame(height: device.statusBarHeight, alignment: .top)
        .allowsHitTesting(false)
    }
}

// MARK: - Sample data

/// A learner two weeks in: a streak, recent lessons, cards and a path.
@MainActor
enum StoreSample {
    static func profile() -> ProfileStore {
        let defaults = UserDefaults(suiteName: "store-screenshots")!
        defaults.removePersistentDomain(forName: "store-screenshots")
        let profile = ProfileStore(defaults: defaults, cloud: nil)
        profile.completeOnboarding(name: "Maya", interestIDs: ["food", "music", "technology", "health"])
        return profile
    }

    static let lessonAnswer = """
    ## Why bread rises

    Bread rises because **yeast** is alive. As it eats the sugars in flour, it breathes out **carbon dioxide**, and that gas gets trapped in the dough.

    ### What happens in the dough
    - **Kneading** builds gluten, a stretchy net of proteins.
    - **Yeast** fills that net with tiny gas bubbles, like balloons.
    - **Baking** makes the gas expand, then sets the bread around it.

    > **Try it:** leave one dough warm and one in the fridge. The warm one rises in an hour; the cold one takes all night.
    """

    static func container() -> ModelContainer {
        let container: ModelContainer
        do {
            container = try ModelContainer(
                for: Schema(AppSchema.models),
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        } catch {
            fatalError("Couldn't make the screenshot store: \(error)")
        }
        let context = container.mainContext
        let calendar = Calendar.current
        let day: (Int) -> Date = { calendar.date(byAdding: .day, value: -$0, to: .now)! }

        // A 12-day streak of quizzed lessons, newest first on Home, and
        // today's goal nearly met.
        let lessons: [(String, String)] = [
            ("What makes chili peppers hot?", "food"),
            ("How does GPS know where I am?", "technology"),
            ("How do vinyl records store sound?", "music"),
            ("What does protein do after a workout?", "health"),
            ("Why do onions make you cry?", "food"),
            ("What makes a password hard to crack?", "technology"),
            ("What is a key signature?", "music"),
            ("Why do we get muscle cramps?", "health"),
        ]
        var next = 0
        for daysAgo in 0..<12 {
            // A question and a quiz each: two of the goal's actions.
            for index in 0..<(daysAgo == 0 ? 2 : 3 + daysAgo % 2) {
                let (title, topic) = lessons[next % lessons.count]
                next += 1
                let when = day(daysAgo).addingTimeInterval(-Double(index) * 3_600)
                let conversation = Conversation(title: title, mode: .student, topic: Topic.find(topic))
                conversation.createdAt = when
                conversation.updatedAt = when
                context.insert(conversation)
                let question = Message(role: .user, text: title)
                question.createdAt = when
                question.conversation = conversation
                context.insert(question)
                QuestionLog.record(question, in: context)
                context.insert(QuizResult(conversation: conversation, correct: 4 + daysAgo % 2, of: 5, now: when))
            }
        }

        // Flashcards from those quizzes, a few due today, reviewed on the
        // days before (today's goal stays one short).
        for (index, (title, topic)) in lessons.enumerated() {
            // The rest were recalled well enough to come back later; three
            // are mastered.
            var schedule = CardSchedule.initial(.now)
            if index >= 3 {
                // Three easy recalls reach a 34-day interval; two, 9 days.
                for daysAgo in index >= 5 ? [40, 30, 10] : [12, 5] {
                    schedule = schedule.next(.easy, now: day(daysAgo))
                }
            }
            let card = ReviewCard(
                front: title,
                back: "**Answer**",
                schedule: schedule,
                interestID: topic,
                now: day(index + 1)
            )
            context.insert(card)
            for daysAgo in 1...min(index + 1, 6) {
                context.insert(ReviewLog(card: card, grade: index.isMultiple(of: 4) ? .hard : .good, now: day(daysAgo)))
            }
        }
        return container
    }

    /// The lesson shown open, with its answer written on device.
    static func lesson(in container: ModelContainer) -> Conversation {
        let context = container.mainContext
        let conversation = Conversation(title: "Why does bread rise?", mode: .student, topic: Topic.find("food"))
        context.insert(conversation)
        let question = Message(role: .user, text: "Why does bread rise?")
        question.conversation = conversation
        context.insert(question)
        let answer = Message(role: .model, text: lessonAnswer, source: .onDevice)
        answer.createdAt = .now.addingTimeInterval(1)
        answer.conversation = conversation
        context.insert(answer)
        return conversation
    }

    static func path(in container: ModelContainer) -> LearningPath {
        let plan: PathPlan
        do {
            plan = try PathPlan(
                PathPlanDraft(
                    title: "Guitar from zero",
                    summary: "Go from holding a guitar to playing your first song.",
                    steps: [
                        PathPlanDraftStep(title: "Meet your guitar", objective: "Name the parts and tune each string."),
                        PathPlanDraftStep(title: "Your first chords", objective: "Play G, C and D cleanly."),
                        PathPlanDraftStep(title: "Strumming patterns", objective: "Keep a steady down-up rhythm."),
                        PathPlanDraftStep(title: "Changing chords smoothly", objective: "Switch chords without stopping."),
                        PathPlanDraftStep(title: "Play a full song", objective: "Put chords and rhythm together."),
                    ]
                ),
                goal: "Learn to play guitar"
            )
        } catch {
            fatalError("Couldn't make the screenshot path: \(error)")
        }
        let path = LearningPath.insert(goal: "Learn to play guitar", plan: plan, topic: Topic.find("music"), level: .beginner, into: container.mainContext)
        for step in path.orderedSteps.prefix(2) {
            step.passedAt = .now.addingTimeInterval(-86_400)
        }
        return path
    }

    /// Options shuffle, so it's drawn until they come in this order: the
    /// right one first, a short one under it, where the callout sits.
    static let quizQuestion: QuizQuestion = {
        let draft = QuizDraftQuestion(
            question: "What makes bread dough rise?",
            answer: "Carbon dioxide from yeast",
            wrongAnswers: ["Melting butter", "Steam from the oven", "Air pushed in by kneading"],
            explanation: "Yeast eats sugars and releases carbon dioxide, which the gluten net traps as bubbles."
        )
        let order = [draft.answer] + draft.wrongAnswers
        while true {
            if let question = QuizQuestion(draft), question.options == order { return question }
        }
    }()

    static func card(in container: ModelContainer) -> ReviewCard {
        let card = ReviewCard(
            front: "Why do minor chords sound sad?",
            back: "**Their third is lowered**\n\nA minor third sits three semitones above the root, a darker, tenser sound than the major third's four.",
            schedule: .initial(.now),
            interestID: "music"
        )
        container.mainContext.insert(card)
        return card
    }
}

/// The app's environment, with sample data.
private extension View {
    func storeEnvironment(_ container: ModelContainer) -> some View {
        self
            .environment(AIRouter(cloudAvailable: { false }))
            .environment(StoreSample.profile())
            .environment(SubscriptionStore(listen: false))
            .environment(ReviewReminders(center: nil))
            .modelContainer(container)
    }
}

// MARK: - Pages

/// The App Store pages, in order. Launch with `-StoreShot 1` (to 7) to show
/// one full screen as an iPhone page.
enum StorePage: Int, CaseIterable {
    case home = 1, lesson, quiz, review, path, speaking, progress

    /// The page given with `-StoreShot`, if any.
    static var launched: StorePage? {
        StorePage(rawValue: UserDefaults.standard.integer(forKey: "StoreShot"))
    }

    /// Made once, so its sample data stays put.
    @MainActor func makeView(for device: StoreDevice = .iPhone, snapshot: UIImage? = nil) -> AnyView {
        let container = StoreSample.container()
        return AnyView(
            StoreShot(
                headline: headline,
                subheadline: subheadline(for: device),
                callout: callout,
                screenBackground: screenBackground
            ) {
                screen(in: container)
            }
            .storeEnvironment(container)
            .environment(\.storeDevice, device)
            .environment(\.storeScreenSnapshot, snapshot)
        )
    }

    var headline: LocalizedStringKey {
        switch self {
        case .home: "Learn anything,\nyour way"
        case .lesson: "Clear lessons\nin seconds"
        case .quiz: "Quiz yourself\nafter every lesson"
        case .review: "Remember it\nfor good"
        case .path: "Reach any goal,\nstep by step"
        case .speaking: "Speak a new\nlanguage"
        case .progress: "Build a daily\nlearning habit"
        }
    }

    func subheadline(for device: StoreDevice) -> LocalizedStringKey {
        switch self {
        case .home: "Ask a question and get a lesson made just for you."
        case .lesson: device == .iPad
            ? "Written for your level by AI that runs privately on your iPad."
            : "Written for your level by AI that runs privately on your iPhone."
        case .quiz: "See what stuck, with an explanation for every answer."
        case .review: "Smart flashcards come back right before you'd forget."
        case .path: "Name a goal and get a learning path in seconds."
        case .speaking: "Hear the phrase, say it, and get tips on your pronunciation."
        case .progress: "Streaks, daily goals and progress in every topic."
        }
    }

    var callout: StoreShot<AnyView>.Callout? {
        switch self {
        case .lesson: .init(symbol: "lock.fill", text: "Private, on-device AI", y: 645)
        case .quiz: .init(symbol: "checkmark", text: "Correct!", color: .green, edge: .trailing, y: 285)
        case .speaking: .init(symbol: "globe", text: "16 languages", color: .blue, edge: .trailing, y: 620)
        case .home, .review, .path, .progress: nil
        }
    }

    /// Behind the status bar and home indicator.
    var screenBackground: Color {
        self == .lesson ? Color(uiColor: .systemBackground) : .canvas
    }

    /// The app screen alone, with its sample data added to `container`.
    @MainActor func screen(in container: ModelContainer) -> AnyView {
        switch self {
        case .home:
            // Home offers Premium once, after onboarding.
            UserDefaults.standard.set(true, forKey: "premiumOffered")
            return AnyView(HomeView(asksQuestion: .constant(false)))

        case .lesson:
            let lesson = StoreSample.lesson(in: container)
            return AnyView(NavigationStack {
                LessonView(conversation: lesson)
            })

        case .quiz:
            let question = StoreSample.quizQuestion
            return AnyView(NavigationStack {
                QuestionPage(
                    question: question,
                    number: 3,
                    total: 5,
                    progress: 0.6,
                    selectedIndex: question.correctIndex,
                    onSelect: { _ in },
                    onNext: {}
                )
                .navigationTitle("Why does bread rise?")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(role: .close) {}
                    }
                }
                .background(.canvas)
            })

        case .review:
            let card = StoreSample.card(in: container)
            return AnyView(NavigationStack {
                ReviewSession(card: card, dueCount: 8, reviewedCount: 4, isRevealed: true, now: .now, onReveal: {}, onGrade: { _ in })
                    .navigationTitle("Review")
                    .background(.canvas)
            })

        case .path:
            let path = StoreSample.path(in: container)
            return AnyView(NavigationStack {
                PathDetailView(path: path, route: .constant([]))
            })

        case .speaking:
            return AnyView(SpeakingSample())

        case .progress:
            return AnyView(ProgressScreen())
        }
    }
}

// MARK: - Banners

/// The product page's landscape artwork: the header at its top, and the
/// image shown in search results instead of the first screenshots.
enum StoreBanner: String, CaseIterable {
    /// 3840 × 1646.
    case header
    /// 3840 × 2560.
    case searchResults

    /// In points, drawn at 2×.
    var size: CGSize {
        switch self {
        case .header: CGSize(width: 1920, height: 823)
        case .searchResults: CGSize(width: 1920, height: 1280)
        }
    }

    var fileName: String {
        switch self {
        case .header: "Header 3840x1646.png"
        case .searchResults: "Search Results 3840x2560.png"
        }
    }

    /// Made once, so its sample data stays put.
    @MainActor func makeView() -> AnyView {
        let container = StoreSample.container()
        // The lesson first, so Home lists it as the latest. Search results
        // show flashcards instead: drawn that large, the lesson's toolbar
        // glass comes out grey.
        let side = self == .header
            ? (StorePage.lesson.screen(in: container), Color(uiColor: .systemBackground))
            : (StorePage.review.screen(in: container), Color.canvas)
        return AnyView(
            StoreBannerView(
                banner: self,
                home: StorePage.home.screen(in: container),
                lesson: side.0,
                lessonBackground: side.1,
                quiz: StorePage.quiz.screen(in: container)
            )
            .storeEnvironment(container)
        )
    }
}

/// The name and headline on the left; Home, a lesson and a quiz fanned out
/// on the right.
private struct StoreBannerView: View {
    let banner: StoreBanner
    let home: AnyView
    let lesson: AnyView
    let lessonBackground: Color
    let quiz: AnyView

    // Each phone at full size, frame included.
    private let phoneSize = CGSize(
        width: StoreDevice.iPhone.size.width + StoreDevice.iPhone.bezel * 2,
        height: StoreDevice.iPhone.size.height + StoreDevice.iPhone.bezel * 2
    )

    var body: some View {
        let size = banner.size
        Group {
            if banner == .header {
                header(size)
            } else {
                searchResults(size)
            }
        }
        .frame(width: size.width, height: size.height)
        .background { StoreBackground() }
        .clipped()
        .environment(\.colorScheme, .light)
    }

    /// Wide and short: the words on the left, the phones on the right.
    /// The phones stand straight: Liquid Glass doesn't draw rotated.
    private func header(_ size: CGSize) -> some View {
        let center = 0.76 * size.height / phoneSize.height
        let side = center * 0.84
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                Label("MindFlow", systemImage: "brain.head.profile")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                Text("Learn anything,\nyour way")
                    .font(.system(size: 92, weight: .heavy, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Lessons, quizzes and flashcards made for you, by AI that runs privately on your iPhone.")
                    .font(.system(size: 32, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .frame(width: size.width * 0.42, alignment: .leading)
            .padding(.leading, size.width * 0.07)

            Spacer(minLength: 0)

            HStack(alignment: .center, spacing: size.width * 0.02) {
                phone(lesson, background: lessonBackground, scale: side)
                    .offset(y: size.height * 0.06)
                phone(home, background: .canvas, scale: center)
                phone(quiz, background: .canvas, scale: side)
                    .offset(y: size.height * 0.06)
            }
            .padding(.trailing, size.width * 0.05)
        }
    }

    /// 3:2: the words across the top, three phones in a row running off
    /// the bottom edge.
    private func searchResults(_ size: CGSize) -> some View {
        let scale = 0.84 * size.height / phoneSize.height
        return VStack(spacing: 22) {
            Text("Learn anything, your way")
                .font(.system(size: 96, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.top, 64)
            Text("Lessons, quizzes and flashcards, by AI that runs privately on your iPhone.")
                .font(.system(size: 36, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
            HStack(alignment: .top, spacing: size.width * 0.04) {
                phone(lesson, background: lessonBackground, scale: scale)
                    .padding(.top, 50)
                phone(home, background: .canvas, scale: scale)
                phone(quiz, background: .canvas, scale: scale)
                    .padding(.top, 50)
            }
            .padding(.top, 30)
        }
        // Runs off the bottom edge, so it's pinned to the top.
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private func phone(_ screen: AnyView, background: Color, scale: CGFloat) -> some View {
        let device = StoreDevice.iPhone
        return DeviceFrame(device: device, background: background) { screen }
            .scaleEffect(scale)
            .frame(width: (device.size.width + device.bezel * 2) * scale, height: (device.size.height + device.bezel * 2) * scale)
    }
}

/// The practice sheet after an attempt. Its model only reaches this state
/// by recording, so the screen is laid out the same way here.
private struct SpeakingSample: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            IconTile(symbol: "waveform", size: 32)
                            Text(PracticeLanguage.spanish.nativeName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.tint)
                        }
                        Text("Buenos días, ¿cómo estás?")
                            .font(.title.bold())
                    }
                    .card(padding: 20, cornerRadius: Theme.Radius.extraLarge)

                    HStack(spacing: 12) {
                        Button {} label: {
                            Label("Listen", systemImage: "speaker.wave.2.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glass)
                        Button {} label: {
                            Label("Say it", systemImage: "mic.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                    }
                    .font(.headline)
                    .controlSize(.large)

                    FeedbackCard(feedback: PronunciationFeedback(
                        heard: "Buenos días, ¿cómo está?",
                        rating: .close,
                        tips: ["Finish “estás” with a clear s, and stress the last syllable: es-TÁS."]
                    ))
                }
                .padding(Theme.Spacing.page)
            }
            .cardBackground()
            .navigationTitle("Practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(role: .close) {}
                }
            }
        }
    }
}

/// A page filling the screen, without the system's status bar and home
/// indicator: the page draws its own phone.
struct StorePageScreen: View {
    @State private var page: AnyView

    init(page: StorePage) {
        _page = State(initialValue: page.makeView())
    }

    var body: some View {
        page
            .ignoresSafeArea()
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
    }
}

/// Writes every page for every device to the app's Documents folder, in
/// `StoreScreenshots/<device>/<page>.png`, at the exact pixel size App
/// Store Connect asks for. Each page is drawn in its own window of the
/// device's size, so sizes bigger than the simulator's screen (like iPad's
/// or the unfolded Duo's) come out right too. Launch with
/// `-StoreExport YES`, wait for "Store screenshots written" in the
/// console, then copy the folder out of
/// `xcrun simctl get_app_container booted <bundle id> data`.
@MainActor
enum StoreExport {
    static var isRequested: Bool { UserDefaults.standard.bool(forKey: "StoreExport") }

    static func run() async {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        let root = URL.documentsDirectory.appending(path: "StoreScreenshots")
        try? FileManager.default.removeItem(at: root)
        // `-StoreDevice duoFolded` (or another case) writes only that size,
        // without the banners and promos.
        let only = UserDefaults.standard.string(forKey: "StoreDevice").flatMap(StoreDevice.init(rawValue:))
        for device in StoreDevice.allCases where only == nil || device == only {
            let folder = root.appending(path: device.folder)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // On a folded iPhone Duo the system draws the screen as on the
            // device, with the tab bar and toolbars in the vertical bar on
            // its trailing edge, when its window fills the scene.
            var usesSystemBars = false
            if #available(iOS 27.1, *) {
                usesSystemBars = device.hasSideStatus
                    && scene.traitCollection.verticalBarEdge != .unspecified
                    && scene.effectiveGeometry.coordinateSpace.bounds.size == device.size
            }
            for page in StorePage.allCases {
                var snapshot: UIImage?
                if usesSystemBars {
                    let container = StoreSample.container()
                    snapshot = await image(
                        of: AnyView(page.screen(in: container).storeEnvironment(container).environment(\.storeDevice, device)),
                        size: device.size,
                        scale: device.scale,
                        sizeClass: device.sizeClass,
                        keepsSafeArea: true,
                        in: scene
                    )
                }
                await write(
                    page.makeView(for: device, snapshot: snapshot),
                    size: device.size,
                    scale: device.scale,
                    sizeClass: device.sizeClass,
                    to: folder.appending(path: "\(page.rawValue).png"),
                    in: scene
                )
            }
        }
        for banner in StoreBanner.allCases where only == nil {
            await write(
                banner.makeView(),
                size: banner.size,
                scale: 2,
                sizeClass: .compact,
                to: root.appending(path: banner.fileName),
                in: scene
            )
        }
        let promos = root.appending(path: "Subscriptions")
        try? FileManager.default.createDirectory(at: promos, withIntermediateDirectories: true)
        for promo in StorePromo.allCases where only == nil {
            await write(
                AnyView(StorePromoView(promo: promo)),
                size: CGSize(width: 512, height: 512),
                scale: 2,
                sizeClass: .compact,
                to: promos.appending(path: promo.fileName),
                in: scene
            )
        }
        print("Store screenshots written to \(root.path())")
    }

    /// Draws `view` in a window of `size` and saves it as a PNG.
    private static func write(
        _ view: AnyView,
        size: CGSize,
        scale: CGFloat,
        sizeClass: UserInterfaceSizeClass,
        to file: URL,
        in scene: UIWindowScene
    ) async {
        let image = await image(of: view, size: size, scale: scale, sizeClass: sizeClass, in: scene)
        try? image.pngData()?.write(to: file)
    }

    /// Draws `view` in a window of `size`. With `keepsSafeArea`, the view
    /// keeps the system's safe area and bars.
    private static func image(
        of view: AnyView,
        size: CGSize,
        scale: CGFloat,
        sizeClass: UserInterfaceSizeClass,
        keepsSafeArea: Bool = false,
        in scene: UIWindowScene
    ) async -> UIImage {
        let controller = UIHostingController(rootView: keepsSafeArea ? view : AnyView(view.ignoresSafeArea()))
        if !keepsSafeArea {
            controller.safeAreaRegions = []
        }
        controller.traitOverrides.horizontalSizeClass = sizeClass == .regular ? .regular : .compact
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        // Lets queries load and the screen settle.
        try? await Task.sleep(for: .seconds(4))
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        window.isHidden = true
        return image
    }
}

/// The subscriptions' promotional images (1024 × 1024), shown on the
/// product page above each plan's name. App Store Connect takes one image
/// for every language, so they carry no text: the logo on the brand
/// gradient, the yearly plan with a warmer glow and more sparkle.
enum StorePromo: String, CaseIterable {
    case monthly, yearly

    var fileName: String { "Premium \(rawValue.capitalized) 1024x1024.png" }
}

private struct StorePromoView: View {
    let promo: StorePromo

    var body: some View {
        let isYearly = promo == .yearly
        ZStack {
            StoreBackground()
            if isYearly {
                Circle()
                    .fill(Color.orange.opacity(0.35))
                    .frame(width: 360)
                    .blur(radius: 90)
                    .offset(x: 120, y: 140)
            }
            // A light disc, so the purple logo stands out from the gradient.
            Circle()
                .fill(.white.opacity(0.2))
                .frame(width: 380)
            Circle()
                .fill(.white.opacity(0.94))
                .frame(width: 300)
                .shadow(color: .black.opacity(0.25), radius: 24, y: 14)
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 200)
                .shadow(color: .black.opacity(0.2), radius: 12, y: 8)
            ForEach(sparkles, id: \.x) { sparkle in
                Image(systemName: "sparkle")
                    .font(.system(size: sparkle.size, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(x: sparkle.x, y: sparkle.y)
            }
        }
        .frame(width: 512, height: 512)
        .clipped()
    }

    /// Positions around the logo; the yearly plan gets more.
    private var sparkles: [(x: CGFloat, y: CGFloat, size: CGFloat)] {
        let monthly: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [(150, -140, 40), (-160, 130, 26)]
        guard promo == .yearly else { return monthly }
        return monthly + [(-150, -150, 30), (170, 110, 22), (5, -205, 18)]
    }
}

/// Shown while `StoreExport` runs.
struct StoreExportScreen: View {
    @State private var isDone = false

    var body: some View {
        Text(isDone ? "Store screenshots written" : "Writing store screenshots…")
            .task {
                await StoreExport.run()
                isDone = true
            }
    }
}

#Preview("Header", traits: .fixedLayout(width: 1920, height: 823)) { StoreBanner.header.makeView() }
#Preview("Search results", traits: .fixedLayout(width: 1920, height: 1280)) { StoreBanner.searchResults.makeView() }
#Preview("Premium Monthly", traits: .fixedLayout(width: 512, height: 512)) { StorePromoView(promo: .monthly) }
#Preview("Premium Yearly", traits: .fixedLayout(width: 512, height: 512)) { StorePromoView(promo: .yearly) }
#Preview("1 Home", traits: .fixedLayout(width: 440, height: 956)) { StorePage.home.makeView() }
#Preview("Home, iPad", traits: .fixedLayout(width: 1032, height: 1376)) { StorePage.home.makeView(for: .iPad) }
#Preview("Home, Duo folded", traits: .fixedLayout(width: 466, height: 678)) { StorePage.home.makeView(for: .duoFolded) }
#Preview("Home, Duo unfolded", traits: .fixedLayout(width: 669, height: 951)) { StorePage.home.makeView(for: .duoUnfolded) }
#Preview("Lesson, Duo unfolded", traits: .fixedLayout(width: 669, height: 951)) { StorePage.lesson.makeView(for: .duoUnfolded) }
#Preview("2 Lesson", traits: .fixedLayout(width: 440, height: 956)) { StorePage.lesson.makeView() }
#Preview("3 Quiz", traits: .fixedLayout(width: 440, height: 956)) { StorePage.quiz.makeView() }
#Preview("4 Review", traits: .fixedLayout(width: 440, height: 956)) { StorePage.review.makeView() }
#Preview("5 Path", traits: .fixedLayout(width: 440, height: 956)) { StorePage.path.makeView() }
#Preview("6 Speaking", traits: .fixedLayout(width: 440, height: 956)) { StorePage.speaking.makeView() }
#Preview("7 Progress", traits: .fixedLayout(width: 440, height: 956)) { StorePage.progress.makeView() }
#endif
