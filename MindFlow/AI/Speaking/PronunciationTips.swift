import FoundationModels

/// What the model writes about an attempt: how to fix the words that came
/// out differently. The rating is worked out without it.
@Generable
struct PronunciationTips {
    @Guide(description: "One short tip for each word to fix, most important first.", .maximumCount(3))
    var tips: [String]
}
