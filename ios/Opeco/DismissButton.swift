import SwiftUI

struct DismissButton: View {
    let title: String
    let pending: Bool
    let action: () -> Void

    init(_ title: String, pending: Bool, action: @escaping () -> Void) {
        self.title = title
        self.pending = pending
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: "xmark")
                    .opacity(pending ? 0 : 1)
                    .overlay {
                        if pending {
                            ProgressView()
                                .controlSize(.mini)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .disabled(pending)
        .accessibilityLabel(title)
        .accessibilityValue(pending ? "Dismissing" : "")
    }
}
