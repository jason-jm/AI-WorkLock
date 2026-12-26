import SwiftUI

struct LockPasswordEditor: View {
    @ObservedObject var lock: ScreenLockController
    let mode: ScreenLockController.Editor
    @ViewState private var current = ""
    @ViewState private var password = ""
    @ViewState private var confirmation = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(mode == .change ? tr("pass.changeTitle") : tr("pass.newTitle"), systemImage: "lock.fill")
                .font(.headline)
            Text(tr("pass.hint"))
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if mode == .change {
                SecureField(tr("pass.current"), text: $current)
            }
            SecureField(tr("pass.new"), text: $password)
            SecureField(tr("pass.repeat"), text: $confirmation)
            if let failure = lock.failure {
                Text(failure).foregroundStyle(.red).font(.callout)
            }
            if mode == .createAndLock {
                Text(tr("pass.immediate"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Button(tr("back")) { lock.cancelEditor() }.keyboardShortcut(.cancelAction)
                Spacer()
                if lock.busy { ProgressView().controlSize(.small) }
                Button(mode == .createAndLock ? tr("pass.saveAndLock") : tr("pass.save")) {
                    let old = current, new = password, repeatValue = confirmation
                    Task {
                        await lock.savePassword(current: old, new: new, confirmation: repeatValue)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(password.isEmpty || confirmation.isEmpty || (mode == .change && current.isEmpty))
            }
        }
        .disabled(lock.busy)
        .textFieldStyle(.roundedBorder)
        .onDisappear {
            current = ""
            password = ""
            confirmation = ""
        }
    }
}
