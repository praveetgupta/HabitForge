import SwiftUI

/// Which view should open the global quick-add sheet. MainTabView owns the sheet; the
/// dashboards place the button on their own root content so pushed screens cover it.
private struct ShowQuickAddKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var showQuickAdd: () -> Void {
        get { self[ShowQuickAddKey.self] }
        set { self[ShowQuickAddKey.self] = newValue }
    }
}

/// The floating "+" that opens a quick todo capture. Kept visually identical to the old
/// TabView overlay, including its VoiceOver label and the "globalQuickAdd" identifier the
/// UI tests tap.
struct QuickAddFAB: View {
    @Environment(\.showQuickAdd) private var showQuickAdd

    var body: some View {
        Button {
            showQuickAdd()
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.blue)
                .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
        }
        // Distinct from the per-tab "+" in the toolbar (which adds a habit or a
        // routine) — without this both read as plain "Add" to VoiceOver.
        .accessibilityLabel("Quick add todo")
        .accessibilityIdentifier("globalQuickAdd")
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }
}
