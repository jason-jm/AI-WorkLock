import SwiftUI

// Use the property wrapper on Command Line Tools installations without the SwiftUI State macro.
typealias ViewState<Value> = SwiftUI.State<Value>

struct MenuView: View {
    @ObservedObject var controller: AwakeController
    @ObservedObject var sleep: SleepScheduler
    @ObservedObject var screenLock: ScreenLockController
    @ViewState private var editingSleep = false
    @AppStorage(AppLanguage.preference) private var language = AppLanguage.automatic

    var body: some View {
        Group {
            if screenLock.isLocked {
                Label(tr("lock.active"), systemImage: "lock.fill")
            } else if let editor = screenLock.editor {
                LockPasswordEditor(lock: screenLock, mode: editor)
            } else if editingSleep {
                SleepEditor(sleep: sleep, controller: controller) { editingSleep = false }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    lockSection
                    sleepSection
                    Divider()
                    options
                    Divider()
                    Toggle(tr("input.option"), isOn: $controller.simulatesInput)
                        .toggleStyle(.checkbox)
                    if controller.simulatesInput {
                        inputSettings
                        if !controller.hasPermission { permissionHint }
                    }
                    Divider()
                    footer
                }
                .disabled(screenLock.busy)
            }
        }
        .padding(14)
        .frame(width: 390)
        .environment(\.locale, AppLanguage.resolve(language).locale)
        .id(language)
        .onAppear { controller.refreshPermission() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            controller.refreshPermission()
        }
        .task(id: controller.isRunning) {
            // While paused the controller's timer is stopped. Poll only while this menu is visible.
            guard !controller.isRunning else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                controller.refreshPermission()
            }
        }
    }

    private var lockSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("lock.name")).fontWeight(.medium)
                    if controller.simulatesInput && controller.hasPermission {
                        Text(tr("lock.key", controller.functionKey.title,
                                AwakeController.format(seconds: Int(controller.intervalSeconds))))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Button(tr("lock.password")) { Task { await screenLock.prepare(lockImmediately: false) } }
                    .help(tr("pass.hint"))
                Button(tr("lock.now")) { Task { await screenLock.prepare(lockImmediately: true) } }
                    .buttonStyle(.borderedProminent)
            }
            Text(tr("lock.hint"))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if sleep.scheduled != nil || controller.autoStopMinutes > 0 {
                Text(tr("lock.hold"))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let failure = screenLock.failure {
                Text(failure).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(10)
        .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
    }

    private var permissionHint: some View {
        Text(tr("input.permission"))
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var sleepSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "moon.zzz.fill")
                    .font(.title3)
                    .foregroundStyle(.indigo)
                    .frame(width: 22)
                if let pending = sleep.scheduled {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pending.title).fontWeight(.medium).monospacedDigit()
                                .fixedSize(horizontal: false, vertical: true)
                            Text(pending.remaining(at: context.date))
                                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    Spacer(minLength: 0)
                    Button(tr("change")) { editingSleep = true }
                    Button(tr("sleep.cancel")) { sleep.cancel() }
                } else {
                    Text(tr("sleep.name")).fontWeight(.medium)
                    Spacer()
                    Button(tr("sleep.set")) { editingSleep = true }
                }
            }
            if let message = sleep.message {
                HStack(alignment: .top) {
                    Text(message).font(.caption).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { sleep.dismissMessage() } label: {
                        Label(tr("dismiss"), systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .background(Color.indigo.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: controller.isRunning ? "cup.and.saucer.fill" : "cup.and.saucer")
                .font(.title2)
                .foregroundStyle(controller.isRunning ? Color.orange : Color.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text("AI-Awake Lockscreen").font(.headline)
                ForEach(controller.statusLines, id: \.self) { line in
                    Text(line)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            Spacer()
            Menu {
                Picker(tr("language"), selection: $language) {
                    Text(tr("system")).tag(AppLanguage.automatic)
                    Divider()
                    ForEach(AppLanguage.allCases, id: \.rawValue) { option in
                        Text(option.name).tag(option.rawValue)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Label(tr("language"), systemImage: "globe").labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(tr("language"))
            Toggle(tr("awake.toggle"), isOn: Binding(
                get: { controller.isRunning },
                set: { $0 ? controller.start() : controller.stop() }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
            .help(tr("awake.toggle"))
        }
    }

    private var inputSettings: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                Text(tr("input.kind")).gridColumnAlignment(.trailing)
                Picker(tr("input.kind"), selection: $controller.action) {
                    ForEach(AwakeAction.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            GridRow {
                Text(controller.action == .mouse ? tr("input.lockKey") : tr("input.key"))
                Picker(tr("input.key"), selection: $controller.functionKey) {
                    ForEach(FunctionKey.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            GridRow {
                Text(tr("input.interval"))
                HStack(spacing: 6) {
                    IntervalField(controller: controller)
                    Stepper(tr("input.interval"), value: $controller.intervalValue,
                            in: (controller.intervalUnit == .seconds ? 5 : 1)...999)
                        .labelsHidden()
                    Picker(tr("input.unit"), selection: $controller.intervalUnit) {
                        ForEach(IntervalUnit.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            GridRow {
                Toggle(tr("input.idle"), isOn: $controller.onlyWhenIdle)
                    .font(.callout)
                    .toggleStyle(.checkbox)
                    .gridCellColumns(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(tr("auto.pause"))
                Spacer()
                Picker(tr("auto.pause"), selection: $controller.autoStopMinutes) {
                    ForEach(AwakeController.autoStopOptions, id: \.self) {
                        Text(AwakeController.autoStopTitle($0)).tag($0)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help(tr("auto.help"))
            }
            Toggle(tr("startup"), isOn: $controller.startOnLaunch)
            Toggle(tr("login"), isOn: Binding(
                get: { controller.launchAtLogin },
                set: { controller.setLaunchAtLogin($0) }
            ))
            if let message = controller.loginItemMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
    }

    private var footer: some View {
        HStack {
            if !controller.simulatesInput {
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                    Text("AI-Awake Lockscreen \(version)").font(.caption).foregroundStyle(.secondary)
                }
            } else if controller.hasPermission {
                Button(tr("input.now")) { controller.performNow() }
            } else {
                Button(tr("input.allow")) {
                    controller.requestInputAccess()
                }
                .help(tr("input.permission"))
            }
            Spacer()
            Button(tr("quit")) { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}

/// Accept partial edits while typing and keep the stored interval in the valid range.
private struct IntervalField: View {
    @ObservedObject var controller: AwakeController
    @ViewState private var draft = ""
    @FocusState private var editing: Bool

    var body: some View {
        TextField(tr("input.interval"), text: $draft)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .frame(width: 52)
            .help(tr("input.range"))
            .focused($editing)
            .onAppear { draft = String(controller.intervalValue) }
            .onSubmit(commit)
            .onChange(of: editing) { if !$0 { commit() } }
            .onChange(of: controller.intervalValue) { value in
                if !editing || Int(draft) != value { draft = String(value) }
            }
            .onChange(of: draft) { value in
                if let n = Int(value), n == AwakeController.validInterval(n, in: controller.intervalUnit),
                   n != controller.intervalValue { controller.intervalValue = n }
            }
    }

    private func commit() {
        let value = Int(draft) ?? controller.intervalValue
        controller.intervalValue = AwakeController.validInterval(value, in: controller.intervalUnit)
        draft = String(controller.intervalValue)
    }
}
