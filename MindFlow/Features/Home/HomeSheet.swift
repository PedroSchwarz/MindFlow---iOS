/// What Home shows in a sheet.
enum HomeSheet: String, Identifiable {
    case progress
    case paywall

    var id: String { rawValue }
}
