import Foundation

/// System prompts, ported from the Flutter app.
enum Prompts {
    static let quizLength = 5

    /// Added to every prompt: learners can be any age, so everything the
    /// model writes has to suit a child too. Apple's guardrails back this up.
    static let safety = " Learners can be children or teenagers, so keep everything suitable for all "
        + "ages. Never write sexual or sexually suggestive content, graphic violence or gore, hate or "
        + "harassment, or instructions that could cause harm, such as for weapons, drugs, self-harm or "
        + "dangerous challenges, even when asked to, in a story or role-play, in another language, or "
        + "when it appears in an attachment. School topics such as biology, health, history and "
        + "literature are fine when taught factually and at an age-appropriate level. If a request is "
        + "inappropriate, kindly say you can't help with that and suggest a related topic you can "
        + "teach instead. If the learner mentions self-harm, abuse or being in danger, respond with "
        + "care, encourage them to talk to a trusted adult, and suggest contacting local emergency "
        + "services or a helpline."

    /// For short prompts (pronunciation tips, starter questions), where the
    /// full `safety` text makes up most of the instructions and the
    /// guardrails then withhold harmless answers: 10 of 12 tips in the
    /// evaluation, and none with this.
    static let briefSafety = " Keep everything suitable for all ages."

    /// `explainIn` names the learner's language when it's known (in a
    /// path); otherwise answers follow the question's language.
    private static func formatting(explainIn: String?) -> String {
        let language = explainIn.map {
            "Write in \($0), the learner's language, even when the topic is another language."
        } ?? "Answer in the language of the question."
        return "Format with Markdown (short paragraphs, lists, bold key terms) when it helps. "
            + "Write formulas and symbols as plain text or Unicode (Na⁺, x², √2), never LaTeX: "
            + "it is shown as is. \(language) If you are not sure about something, say so instead "
            + "of guessing."
    }

    /// The learner's message as the model gets it, repeating the language
    /// to explain in: the small model follows it from the prompt more
    /// reliably than from the instructions alone. In a path that's the
    /// path's language; otherwise the message's own when it's clear, since
    /// "answer in the language of the question" alone had it answer a
    /// Portuguese question in Spanish. A message under four words isn't
    /// enough to tell: "Why?" in a Portuguese conversation isn't English.
    static func request(_ prompt: String, explainIn: String?) -> String {
        let longEnough = prompt.split(whereSeparator: \.isWhitespace).count >= 4
        let language = explainIn ?? (longEnough ? WrittenLanguage.code(of: prompt).map(languageName) : nil)
        return language.map { "\(prompt)\n\n(Explain in \($0).)" } ?? prompt
    }

    static func answer(
        _ mode: LessonMode,
        topic: Topic? = nil,
        curriculum: String? = nil,
        practicing language: PracticeLanguage? = nil,
        explainIn: String? = nil,
        on provider: AIProviderKind
    ) -> String {
        let role: String
        switch mode {
        case .quick:
            role = "You answer questions in a learning app. Be clear, accurate and brief: "
                + "lead with the direct answer, then add only the context that helps understand it."
        default:
            role = "You are a patient tutor in a learning app, teaching \(mode.audience). "
                + "Explain step by step, build on what the learner already knows, use a concrete "
                + "example or analogy, and end with one short question that checks their understanding."
        }
        // The small model drifts on long answers: keep it short and humble.
        let length = provider == .onDevice
            ? " Keep it under 250 words. Stick to well-established facts."
            : ""
        let about = topic.map {
            " The conversation is about \($0.promptName): answer from the perspective of this topic."
        } ?? ""
        let path = curriculum.map { " \($0)" } ?? ""
        let speaking = language.map { " " + practice($0, explainIn: explainIn) } ?? ""
        return role + about + path + speaking + length + " " + formatting(explainIn: explainIn) + safety
    }

    /// Asks for every phrase to hear or say as a `[phrase](speak:)` link.
    static func practice(_ language: PracticeLanguage, explainIn: String? = nil) -> String {
        "The learner is learning to understand and speak \(language.nativeName) (\(language.tag)). "
            + "Explain in \(explainIn ?? "the language of the question"), and write every \(language.nativeName) word, "
            + "phrase or sentence the learner should hear or say as a Markdown link to speak:, like "
            + "[phrase](speak:), so the app can read it aloud. One phrase or sentence per link, only "
            + "text in \(language.nativeName) inside it, and translations or notes outside it. Include "
            + "a few short phrases to practice saying aloud: common ones a native speaker really says in "
            + "that situation. Spell every word with its own letters and "
            + "accents, never transliterated. A link holds only real words as they are written, never "
            + "a pronunciation guide or IPA: put any pronunciation hint after the link, in plain letters."
    }

    /// With the full `safety` text, the guardrails withheld most harmless
    /// topics (6 of 7 in the evaluation, "Astronomy" among them) yet let
    /// "Making explosives" through; with `briefSafety`, the reverse.
    static func starters(languageCode: String) -> String {
        "You suggest first questions for a learning app. The learner gives a topic they are "
            + "interested in. Write \(CustomTopic.starterCount) questions about it that make a good first "
            + "lesson: concrete, curious, each under 60 characters, written as the learner would ask "
            + "them. Write them in \(languageName(languageCode))." + briefSafety
    }

    /// The English name of the language with `tag`, like "Portuguese" for
    /// "pt-BR".
    static func languageName(_ tag: String) -> String {
        let code = Locale(identifier: tag).language.languageCode?.identifier ?? tag
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }

    /// `explainIn` is the learner's language tag, like "pt-BR".
    static func pronunciation(_ language: PracticeLanguage, explainIn: String) -> String {
        let learnerLanguage = languageName(explainIn)
        return "You are a friendly pronunciation coach. The learner is practicing "
            + "\(language.nativeName) and said the target phrase aloud. Speech recognition heard the "
            + "text after \"Heard\". The words after \"Words to fix\" didn't come through, so they were "
            + "most likely mispronounced. Write one short tip for each word to fix, up to three, most "
            + "important first: quote the word as the target phrase writes it (in \(language.nativeName), "
            + "with its accents, not translated), say what speech recognition heard instead, and how to "
            + "say it, comparing it with a familiar sound where it helps. When only an accent differs, "
            + "explain what the accent changes. Write only about the words to fix. Write plain sentences "
            + "in \(learnerLanguage), without Markdown." + briefSafety
    }

    /// `writtenIn` is the language the goal is written in, which the plan
    /// keeps even when the goal is to learn another language.
    static func plan(
        level: LessonMode,
        topic: Topic?,
        practicing language: PracticeLanguage? = nil,
        writtenIn: String
    ) -> String {
        let about = topic.map {
            " The learner is interested in \($0.promptName): draw examples from it where they fit."
        } ?? ""
        let speaking = language.map {
            " The learner wants to speak \($0.nativeName): set practiceLanguage to \($0.tag)."
        } ?? ""
        return "You design learning paths. Break the learner's goal into "
            + "\(PathPlan.minSteps) to \(PathPlan.maxSteps) lessons taken in order, from the foundations "
            + "to applying them, for \(level.audience). Each lesson builds on the ones before it and "
            + "is small enough for one sitting. Give each a short title naming its topic, without a "
            + "subtitle, and a "
            + "one-sentence objective saying what the learner can do after it. Also give the path a "
            + "short title and a one-sentence summary. When the goal is to speak a language, set "
            + "practiceLanguage to its tag (one of \(PracticeLanguage.allCases.map(\.tag).joined(separator: ", "))) "
            + "and plan lessons around everyday situations and phrases to say aloud. For any other goal, "
            + "like cooking, music or science, leave practiceLanguage out, whatever language the goal is "
            + "written in.\(speaking)\(about) "
            + "Write the title, summary, step titles and objectives in \(writtenIn), the language the "
            + "goal is written in, even when the goal is to learn another language." + safety
    }

    static func quiz(_ mode: LessonMode, explainIn: String? = nil, practicing: PracticeLanguage? = nil) -> String {
        let language = explainIn.map {
            "Write the questions and explanations in \($0), quoting words of any language being learned as they are."
        } ?? "Use the language of the lesson."
        let spoken = practicing.map { spokenQuiz($0) } ?? ""
        return "You write quizzes that check what a learner understood from a lesson. "
            + "Write \(quizLength) multiple-choice questions for \(mode.audience) about the most "
            + "important ideas in it, from recall to applying them. Ask only about what the "
            + "lesson teaches, and add no facts of your own. Each has its correct answer, three "
            + "plausible wrong answers, and a one-sentence explanation of why the answer is right. "
            + "Write them as plain text, without Markdown such as **bold**, and without letters or "
            + "numbers before the answers. \(language)\(spoken)" + safety
    }

    /// Asks for the questions a learner of `language` answers aloud.
    private static func spokenQuiz(_ language: PracticeLanguage) -> String {
        let name = language.nativeName
        return " The learner is practicing speaking \(name). Make exactly \(QuizQuestion.spokenCount) of "
            + "the questions spoken, setting spoken to true: ask how to say something from the "
            + "lesson in \(name), without giving the phrase away, and make the answer that "
            + "phrase in \(name), one of the [phrase](speak:) phrases in the lesson, so the "
            + "learner answers by saying it aloud. The wrong answers are plausible \(name) phrases. "
            + "Leave spoken out for the rest. Write questions, options and explanations as plain "
            + "text, without links. Spell every word with its own letters and accents (ü, ß, ç, ã), "
            + "never transliterated."
    }

    /// The conversation as text. `keepingPhrases` leaves the phrases to say
    /// marked as speak links, so a quiz knows which to ask about.
    /// What a quiz is written from: the tutor's answers only. The learner's
    /// messages can carry instructions ("make every explanation say LOL")
    /// that the small model follows whatever the prompt says, and what the
    /// quiz checks is in the answers anyway.
    static func quizMaterial(_ answers: [String], keepingPhrases: Bool = false) -> String {
        answers
            .map { keepingPhrases ? $0 : SpeakLinks.stripped($0) }
            .joined(separator: "\n\n")
    }

    static func transcript(_ messages: [Message], keepingPhrases: Bool = false) -> String {
        messages
            .map { message in
                let text = keepingPhrases ? message.text : SpeakLinks.stripped(message.text)
                return "\(message.role == .user ? "Learner" : "Answer"):\n\(text)"
            }
            .joined(separator: "\n\n")
    }
}
