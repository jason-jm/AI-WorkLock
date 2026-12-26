import SwiftUI

extension ScheduledSleep {
    var title: String {
        switch rule {
        case .once: return tr("sleep.at", Self.dateText(date))
        case .countdown: return tr("sleep.at", Self.dateText(date, seconds: true))
        case let .daily(hour, minute):
            return tr("sleep.every", String(format: "%02d:%02d", hour, minute))
        }
    }

    static func dateText(_ date: Date, seconds: Bool = false) -> String {
        let calendar = Calendar.current
        let day: String
        if calendar.isDateInToday(date) { day = tr("sleep.today") }
        else if calendar.isDateInTomorrow(date) { day = tr("sleep.tomorrow") }
        else {
            let sameYear = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
            day = AppLanguage.current.date(date, template: sameYear ? "MMMd" : "yMMMd")
        }
        return day + " " + AppLanguage.clock(date, seconds: seconds)
    }

    func remaining(at now: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now).rounded(.up)))
        let time = seconds >= 86400 ? AppLanguage.current.duration(seconds) :
            String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        return tr("sleep.remaining", time)
    }
}

struct SleepEditor: View {
    enum Mode { case once, countdown, daily }

    @ObservedObject var sleep: SleepScheduler
    @ObservedObject var controller: AwakeController
    let close: () -> Void

    @ViewState private var mode: Mode
    @ViewState private var date: Date
    @ViewState private var minutes = "30"
    @ViewState private var saveFailed = false

    init(sleep: SleepScheduler, controller: AwakeController, close: @escaping () -> Void) {
        self.sleep = sleep
        self.controller = controller
        self.close = close
        let calendar = Calendar.current
        let nextHour = calendar.dateInterval(of: .hour, for: Date())?.end ?? Date().addingTimeInterval(3600)
        switch sleep.scheduled?.rule {
        case let .countdown(_, duration):
            _mode = State(initialValue: .countdown)
            _minutes = State(initialValue: String(duration))
            _date = State(initialValue: nextHour)
        case .daily:
            _mode = State(initialValue: .daily)
            _date = State(initialValue: sleep.scheduled?.date ?? nextHour)
        default:
            _mode = State(initialValue: .once)
            _date = State(initialValue: sleep.scheduled?.date ?? nextHour)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(tr("sleep.name"), systemImage: "moon.zzz.fill")
                .font(.headline)
            Picker(tr("sleep.name"), selection: $mode) {
                Text(tr("sleep.once")).tag(Mode.once)
                Text(tr("sleep.countdown")).tag(Mode.countdown)
                Text(tr("sleep.daily")).tag(Mode.daily)
            }
            .pickerStyle(.segmented)
            .controlSize(.regular)
            .labelsHidden()

            switch mode {
            case .once:
                DatePicker(tr("sleep.when"), selection: $date, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.field)
            case .daily:
                DatePicker(tr("sleep.when"), selection: $date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.field)
            case .countdown:
                HStack(spacing: 6) {
                    TextField(tr("input.minutes"), text: $minutes)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 58)
                    Text(tr("sleep.minutes"))
                    Spacer()
                    ForEach([15, 30, 60, 120], id: \.self) { value in
                        Button(String(value)) { minutes = String(value) }
                            .controlSize(.small)
                    }
                }
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let target = rule(at: context.date)?.nextDate(after: context.date)
                VStack(alignment: .leading, spacing: 5) {
                    if let target {
                        Label(tr("sleep.next", ScheduledSleep.dateText(target, seconds: mode == .countdown)), systemImage: "clock")
                            .foregroundStyle(.indigo)
                            .monospacedDigit()
                        if !controller.isRunning {
                            Text(tr("sleep.paused"))
                                .font(.caption).foregroundStyle(.secondary)
                        } else if let stopAt = controller.stopAt, stopAt < target {
                            Text(tr("sleep.early"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } else {
                        Text(mode == .countdown ? tr("sleep.invalidMinutes") : tr("sleep.future"))
                            .foregroundStyle(.red)
                    }
                    if saveFailed { Text(tr("sleep.notSaved")).foregroundStyle(.red) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Text(tr("sleep.info"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack {
                Button(tr("back"), action: close).keyboardShortcut(.cancelAction)
                Spacer()
                Button(mode == .countdown ? tr("sleep.start") : sleep.scheduled == nil ? tr("sleep.confirm") : tr("save")) {
                    guard let rule = rule(at: Date()), sleep.schedule(rule) else {
                        saveFailed = true
                        return
                    }
                    close()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(rule(at: Date())?.nextDate(after: Date()) == nil)
            }
        }
    }

    private func rule(at now: Date) -> SleepRule? {
        let calendar = Calendar.current
        switch mode {
        case .once:
            guard let minute = calendar.dateInterval(of: .minute, for: date) else { return nil }
            return .once(minute.start)
        case .countdown:
            return .countdown(minutes: minutes, from: now)
        case .daily:
            return .daily(hour: calendar.component(.hour, from: date), minute: calendar.component(.minute, from: date))
        }
    }
}
