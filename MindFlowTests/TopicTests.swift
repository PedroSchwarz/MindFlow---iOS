import Testing
@testable import MindFlow

@Suite struct TopicTests {
    private func topics(_ ids: String...) -> [Topic] { Topic.ordered(ids) }

    @Test func startersTakeEachTopicsFirstQuestionBeforeAnySecond() {
        let starters = Topic.starters(for: topics("technology", "music", "food"))
        #expect(starters.map(\.id) == ["technology-0", "music-0", "food-0", "technology-1"])
    }

    @Test func startersStopWhenTopicsRunOut() {
        let starters = Topic.starters(for: topics("health"))
        #expect(starters.map(\.id) == ["health-0", "health-1"])
    }

    @Test func noTopicsNoStarters() {
        #expect(Topic.starters(for: []).isEmpty)
    }

    @Test func orderedFollowsTheCatalogAndDropsUnknownIDs() {
        #expect(Topic.ordered(["food", "nope", "technology"]).map(\.id) == ["technology", "food"])
    }

    @Test func findReturnsNilForMissingTopics() {
        #expect(Topic.find(nil) == nil)
        #expect(Topic.find("deleted") == nil)
        #expect(Topic.find("music")?.id == "music")
    }

    @Test func answerPromptNamesTheTopic() {
        let prompt = Prompts.answer(.student, topic: Topic.find("music"), on: .cloud)
        #expect(prompt.contains("The conversation is about music"))
        #expect(!Prompts.answer(.student, on: .cloud).contains("The conversation is about"))
    }
}
