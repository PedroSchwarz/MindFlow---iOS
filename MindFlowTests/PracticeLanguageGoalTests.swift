import Testing
@testable import MindFlow

struct PracticeLanguageGoalTests {
    @Test(arguments: [
        ("I want to learn German for an Europe trip next year", PracticeLanguage.german),
        ("Speak Spanish with my in-laws", .spanish),
        ("Basic Japanese for travel", .japanese),
        ("Quero aprender inglês para o trabalho", .english),
        ("Aprender a hablar francés", .french),
        ("Learn Mandarin", .chinese),
        ("Learn Polish before moving to Kraków", .polish),
        ("日本語を話したい", .japanese),
    ])
    func findsTheLanguageToSpeak(goal: String, language: PracticeLanguage) {
        #expect(PracticeLanguage.learned(in: goal) == language)
    }

    @Test(arguments: [
        "The history of the German empire",
        "Read Russian literature",
        "Learn French cooking",
        "Learn to polish my resume",
        "Understand how investing works",
        "German", // a name alone doesn't say what about it
    ])
    func ignoresOtherGoals(goal: String) {
        #expect(PracticeLanguage.learned(in: goal) == nil)
    }
}
