import SwiftUI

enum OliviaTheme {
    static let ivory = Color(red: 0.055, green: 0.06, blue: 0.07)
    static let charcoal = Color(red: 0.94, green: 0.94, blue: 0.93)
    static let olive = Color(red: 0.94, green: 0.23, blue: 0.20) // Kept as an API alias for the red route accent.
    static let peach = Color(red: 0.82, green: 0.84, blue: 0.87)
    static let card = Color(red: 0.10, green: 0.11, blue: 0.13)
    static let primaryButton = Color(red: 0.77, green: 0.10, blue: 0.08)
    static let danger = Color(red: 1.0, green: 0.36, blue: 0.31)
}
private struct TabClearanceKey: EnvironmentKey { static let defaultValue: CGFloat = 80 }
extension EnvironmentValues {
    var strideTabClearance: CGFloat {
        get { self[TabClearanceKey.self] }
        set { self[TabClearanceKey.self] = newValue }
    }
}
private struct AthleteTabContent: ViewModifier {
    @Environment(\.strideTabClearance) private var clearance
    func body(content: Content) -> some View { content.safeAreaPadding(.bottom, clearance) }
}
private struct OliviaSurface: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(OliviaTheme.ivory).foregroundStyle(OliviaTheme.charcoal)
            .toolbarBackground(OliviaTheme.ivory, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
            .listStyle(.plain)
            .buttonBorderShape(.roundedRectangle(radius: 3))
    }
}
extension View {
    func oliviaSurface() -> some View { modifier(OliviaSurface()) }
    func athleteTabContent() -> some View { modifier(AthleteTabContent()) }
}
struct OliviaCoachLine: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("OLIVIA").font(.caption.bold()).foregroundStyle(OliviaTheme.olive)
            Text(text).font(.headline)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
