import AppKit
import Foundation
import LocalAuthentication
import SwiftUI

@main
struct LidAwakeApp: App {
    @StateObject private var controller = SleepController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(controller)
                .frame(width: 316)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

private struct ContentView: View {
    @EnvironmentObject private var controller: SleepController
    @State private var durationChoice = DurationChoice.hours(2)
    @State private var customUnit = CustomUnit.minutes
    @State private var customMinutes = "30"
    @State private var customHours = "3"

    private let accentEmerald = Color(red: 0.07, green: 0.72, blue: 0.42)

    var body: some View {
        VStack(spacing: 16) {
            topBar

            dialHero
                .padding(.top, 2)

            if controller.passwordlessReady == false {
                setupButton
            }

            if !controller.isSleepDisabled {
                durationSelector
            }

            primaryActionButton

            footerNote
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .ignoresSafeArea(.container, edges: .top)
        .animation(.snappy(duration: 0.22), value: controller.isSleepDisabled)
        .animation(.snappy(duration: 0.18), value: durationChoice)
        .onChange(of: durationChoice) { _, _ in
            controller.clearExpiredNotice()
        }
        .task {
            controller.refreshPowerState()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            controller.refreshPowerState()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.screensDidWakeNotification)) { _ in
            controller.refreshPowerState(probe: false)
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            // 为左上角系统红黄绿窗口按钮预留视觉平衡空间
            Color.clear
                .frame(width: 58, height: 22)

            Spacer()

            Text("别睡")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                settingsMenu
            }
            .frame(width: 58, height: 22)
        }
    }

    private var settingsMenu: some View {
        Menu {
            Section("验证方式") {
                Button {
                    controller.authPolicy = .touchIDCached
                } label: {
                    if controller.authPolicy == .touchIDCached {
                        Label("Touch ID（12h 免重复）", systemImage: "checkmark")
                    } else {
                        Text("Touch ID（12h 免重复）")
                    }
                }

                Button {
                    controller.authPolicy = .none
                } label: {
                    if controller.authPolicy == .none {
                        Label("免验证", systemImage: "checkmark")
                    } else {
                        Text("免验证")
                    }
                }
            }

            Divider()

            Button("刷新状态") {
                controller.refreshPowerState()
            }

            Button("关于…") {
                UpdatePrompt.show()
            }

            Divider()

            Button("退出") {
                ExitPrompt.request(isProtectionActive: controller.isSleepDisabled)
            }
            .keyboardShortcut("q")
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    // MARK: - Center Dial Hero

    private var dialHero: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.07), lineWidth: 5)

            if controller.isSleepDisabled {
                Circle()
                    .trim(from: 0, to: controller.progressFraction)
                    .stroke(
                        accentEmerald,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.5), value: controller.progressFraction)
            }

            VStack(spacing: 5) {
                if controller.isActive, let endDate = controller.endDate {
                    Text("合盖不休眠")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(accentEmerald)

                    Text(controller.countdownDigits)
                        .font(.system(size: 28, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)

                    Text("\(endDate.formatted(date: .omitted, time: .shortened)) 恢复")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                } else if controller.isSleepDisabled {
                    Image(systemName: "lock.laptopcomputer")
                        .font(.system(size: 19))
                        .foregroundStyle(accentEmerald)

                    Text("合盖不休眠")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))

                    Text("未设时限")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                } else {
                    Image(systemName: "moon.zzz")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(controller.didJustExpire ? accentEmerald : .secondary)

                    Text(selectedDurationLabel)
                        .font(.system(size: 24, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(.primary)

                    Text(controller.didJustExpire ? "已自动恢复" : "合盖会休眠")
                        .font(.system(size: 11.5, weight: controller.didJustExpire ? .medium : .regular))
                        .foregroundStyle(controller.didJustExpire ? accentEmerald : .secondary)
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(width: 152, height: 152)
    }

    // MARK: - Duration Pills

    private var durationSelector: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                durationPill("1h", choice: .hours(1))
                durationPill("2h", choice: .hours(2))
                durationPill("4h", choice: .hours(4))
                durationPill("8h", choice: .hours(8))
                durationPill("自定", choice: .custom)
            }

            if durationChoice == .custom {
                HStack(spacing: 8) {
                    TextField(
                        customUnit == .minutes ? "1–1440" : "0.1–24",
                        text: customUnit == .minutes ? $customMinutes : $customHours
                    )
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .frame(width: 76)
                    .font(.system(size: 12.5).monospacedDigit())

                    HStack(spacing: 2) {
                        unitPill("分钟", unit: .minutes)
                        unitPill("小时", unit: .hours)
                    }
                    .padding(2)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.06))
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func unitPill(_ title: String, unit: CustomUnit) -> some View {
        let isSelected = customUnit == unit
        return Button {
            customUnit = unit
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? accentEmerald : .secondary)
                .padding(.horizontal, 10)
                .frame(height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(isSelected ? Color(nsColor: .controlBackgroundColor) : .clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(controller.isWorking)
    }

    private func durationPill(_ title: String, choice: DurationChoice) -> some View {
        let isSelected = durationChoice == choice
        return Button {
            durationChoice = choice
        } label: {
            Text(title)
                .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular, design: .rounded))
                .foregroundStyle(isSelected ? accentEmerald : .primary.opacity(0.78))
                .frame(maxWidth: .infinity)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? accentEmerald.opacity(0.15) : Color.primary.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isSelected ? accentEmerald.opacity(0.45) : .clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(controller.isWorking)
    }

    // MARK: - Primary Action & Setup

    private var setupButton: some View {
        Button {
            controller.installPasswordless()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "key.horizontal")
                Text("完成首次授权")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.orange)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(controller.isWorking)
    }

    private var primaryActionButton: some View {
        Group {
            if controller.isSleepDisabled {
                Button {
                    controller.stop()
                } label: {
                    HStack(spacing: 6) {
                        if controller.isWorking {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text("恢复休眠")
                            .font(.system(size: 13.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    )
                }
                .buttonStyle(.plain)
                .disabled(controller.isWorking)
            } else {
                let disabled = controller.isWorking || selectedDuration == nil
                Button {
                    controller.start(for: selectedDuration)
                } label: {
                    HStack(spacing: 6) {
                        if controller.isWorking {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else if controller.requiresTouchIDNow {
                            Image(systemName: "touchid")
                                .font(.system(size: 14, weight: .medium))
                        }
                        Text("开启不休眠")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(disabled ? Color.gray.opacity(0.35) : accentEmerald)
                    )
                }
                .buttonStyle(.plain)
                .disabled(disabled)
            }
        }
    }

    private var footerNote: some View {
        Group {
            if let errorMessage = controller.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            } else {
                Text("保持通风，勿放入包内")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - Helpers

    private var selectedDuration: TimeInterval? {
        switch durationChoice {
        case let .hours(hours):
            return hours * 60 * 60
        case .custom:
            switch customUnit {
            case .minutes:
                guard let mins = Double(customMinutes.trimmingCharacters(in: .whitespaces)),
                      mins >= 1, mins <= 1_440 else {
                    return nil
                }
                return mins * 60
            case .hours:
                guard let hours = Double(customHours.trimmingCharacters(in: .whitespaces)),
                      hours > 0, hours <= 24 else {
                    return nil
                }
                return hours * 60 * 60
            }
        }
    }

    private var selectedDurationLabel: String {
        switch durationChoice {
        case let .hours(hours):
            return "\(Int(hours)) 小时"
        case .custom:
            switch customUnit {
            case .minutes:
                guard let mins = Double(customMinutes.trimmingCharacters(in: .whitespaces)),
                      mins >= 1, mins <= 1_440 else {
                    return "-- 分钟"
                }
                if mins.truncatingRemainder(dividingBy: 1) == 0 {
                    return "\(Int(mins)) 分钟"
                }
                return String(format: "%.1f 分钟", mins)
            case .hours:
                guard let hours = Double(customHours.trimmingCharacters(in: .whitespaces)),
                      hours > 0, hours <= 24 else {
                    return "-- 小时"
                }
                if hours.truncatingRemainder(dividingBy: 1) == 0 {
                    return "\(Int(hours)) 小时"
                }
                return String(format: "%.1f 小时", hours)
            }
        }
    }
}

private enum DurationChoice: Hashable {
    case hours(Double)
    case custom
}

private enum CustomUnit: Hashable {
    case minutes
    case hours
}

private enum AuthPolicy: String, CaseIterable, Hashable {
    case touchIDCached
    case none
}

@MainActor
private final class SleepController: ObservableObject {
    @Published private(set) var isSleepDisabled = false {
        didSet {
            updateAppNapActivity()
        }
    }
    @Published private(set) var endDate: Date?
    @Published private(set) var totalDuration: TimeInterval = 7200
    @Published private(set) var isWorking = false
    @Published var errorMessage: String?
    @Published private(set) var passwordlessReady: Bool?
    @Published private(set) var authValidUntil: Date?
    @Published private(set) var didJustExpire = false

    @Published var authPolicy: AuthPolicy {
        didSet {
            defaults.set(authPolicy.rawValue, forKey: authPolicyKey)
        }
    }

    private static let authCacheWindow: TimeInterval = 12 * 60 * 60
    private let defaults = UserDefaults.standard
    private let endDateKey = "lidAwake.endDate"
    private let totalDurationKey = "lidAwake.totalDuration"
    private let authPolicyKey = "lidAwake.authPolicy"
    private let authValidUntilKey = "lidAwake.authValidUntil"
    private var ticker: Timer?
    private var appNapActivity: NSObjectProtocol?
    private var wakeObservers: [NSObjectProtocol] = []
    private var prefsDirFD: Int32 = -1
    private var prefsWatcher: DispatchSourceFileSystemObject?
    private var prefsDebounceWorkItem: DispatchWorkItem?

    init() {
        if let rawPolicy = defaults.string(forKey: authPolicyKey),
           let savedPolicy = AuthPolicy(rawValue: rawPolicy) {
            authPolicy = savedPolicy
        } else {
            authPolicy = .touchIDCached
        }
        if let record = PrivilegedPowerControl.activeTimerRecord() {
            endDate = Date(timeIntervalSince1970: record.endEpoch)
            totalDuration = record.totalDuration
            defaults.set(totalDuration, forKey: totalDurationKey)
            defaults.set(endDate, forKey: endDateKey)
        } else {
            endDate = defaults.object(forKey: endDateKey) as? Date
            let savedTotal = defaults.double(forKey: totalDurationKey)
            if savedTotal > 0 {
                totalDuration = savedTotal
            }
        }
        authValidUntil = defaults.object(forKey: authValidUntilKey) as? Date
        startTicker()
        registerSystemPowerObservers()
        startPowerPrefsWatcher()
    }

    private func registerSystemPowerObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.willSleepNotification,
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.screensDidWakeNotification
        ] {
            let obs = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshPowerState(probe: false)
                }
            }
            wakeObservers.append(obs)
        }
    }

    private func startPowerPrefsWatcher() {
        // 监听 /Library/Preferences 目录写入事件：cfprefsd 更新 com.apple.PowerManagement.plist 时毫秒级触发复核
        let fd = open("/Library/Preferences", O_EVTONLY)
        guard fd >= 0 else { return }
        prefsDirFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.prefsDebounceWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    if self.endDate != nil || PrivilegedPowerControl.activeTimerRecord() != nil {
                        self.refreshPowerState(probe: false)
                    }
                }
            }
            self.prefsDebounceWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: item)
        }
        source.setCancelHandler {
            close(fd)
        }
        prefsWatcher = source
        source.resume()
    }

    var isActive: Bool {
        guard let endDate else { return false }
        return endDate > Date() && isSleepDisabled
    }

    var isAuthCacheValid: Bool {
        guard let authValidUntil else { return false }
        return authValidUntil > Date()
    }

    var requiresTouchIDNow: Bool {
        authPolicy == .touchIDCached && !isAuthCacheValid && passwordlessReady != false
    }

    var progressFraction: CGFloat {
        guard isActive, let endDate, totalDuration > 0 else {
            return isSleepDisabled ? 1.0 : 0.0
        }
        let remaining = max(0, endDate.timeIntervalSinceNow)
        return CGFloat(min(1.0, max(0.02, remaining / totalDuration)))
    }

    var countdownDigits: String {
        guard let endDate else { return "00:00" }
        let seconds = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    func clearExpiredNotice() {
        if didJustExpire {
            didJustExpire = false
        }
    }

    func start(for duration: TimeInterval?) {
        guard let duration else {
            errorMessage = "时长范围：1 分钟 – 24 小时"
            return
        }

        isWorking = true
        errorMessage = nil
        didJustExpire = false

        Task {
            let seconds = max(1, Int(duration))
            do {
                let sudoReady = await CommandRunner.canRunPasswordlessSudo()
                passwordlessReady = sudoReady

                if !sudoReady {
                    try await PasswordlessSetup.installAndStart(seconds: seconds)
                    let validUntil = Date().addingTimeInterval(Self.authCacheWindow)
                    authValidUntil = validUntil
                    defaults.set(validUntil, forKey: authValidUntilKey)
                    passwordlessReady = true
                } else {
                    if authPolicy == .touchIDCached && !isAuthCacheValid {
                        try await BiometricAuthenticator.authenticate(reason: "开启合盖不休眠")
                        let validUntil = Date().addingTimeInterval(Self.authCacheWindow)
                        authValidUntil = validUntil
                        defaults.set(validUntil, forKey: authValidUntilKey)
                    }
                    try await PrivilegedPowerControl.start(for: seconds)
                }

                let newEndDate = Date().addingTimeInterval(duration)
                totalDuration = duration
                endDate = newEndDate
                defaults.set(duration, forKey: totalDurationKey)
                defaults.set(newEndDate, forKey: endDateKey)
                isSleepDisabled = true
            } catch {
                if let commandError = error as? CommandError, commandError.isCancelled {
                    // 用户主动取消指纹验证时不显示红字错误
                } else {
                    errorMessage = errorText(for: error, action: "未能开启")
                }
                refreshPowerState(probe: false)
            }
            isWorking = false
        }
    }

    func stop() {
        isWorking = true
        errorMessage = nil
        didJustExpire = false

        Task {
            do {
                let sudoReady = await CommandRunner.canRunPasswordlessSudo()
                if sudoReady {
                    try await PrivilegedPowerControl.stop()
                } else {
                    try await PasswordlessSetup.installAndStop()
                }
                endDate = nil
                defaults.removeObject(forKey: endDateKey)
                defaults.removeObject(forKey: totalDurationKey)
                isSleepDisabled = false
                passwordlessReady = true
            } catch {
                if let commandError = error as? CommandError, commandError.isCancelled {
                    // 用户主动取消
                } else {
                    errorMessage = errorText(for: error, action: "未能恢复")
                }
                refreshPowerState(probe: false)
            }
            isWorking = false
        }
    }

    func refreshPowerState(probe: Bool = true) {
        Task {
            do {
                if let record = PrivilegedPowerControl.activeTimerRecord() {
                    let recordEnd = Date(timeIntervalSince1970: record.endEpoch)
                    endDate = recordEnd
                    totalDuration = record.totalDuration
                    defaults.set(record.totalDuration, forKey: totalDurationKey)
                    defaults.set(recordEnd, forKey: endDateKey)
                }

                let output = try await CommandRunner.output(executable: "/usr/bin/pmset", arguments: ["-g"])
                var sleepDisabledNow = output.range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil

                let activeTimerAlive = (endDate.map { $0 > Date() } ?? false) && PrivilegedPowerControl.hasActiveTimerProcess()
                if !sleepDisabledNow && activeTimerAlive {
                    // 外部电源管理软件（如 AlDente）修改 PowerManagement.plist 将 SleepDisabled 重置为 0 时，立即重申 disablesleep 1。
                    try? await CommandRunner.runSudo(executable: "/usr/bin/pmset", arguments: ["-a", "disablesleep", "1"])
                    if let healed = try? await CommandRunner.output(executable: "/usr/bin/pmset", arguments: ["-g"]) {
                        sleepDisabledNow = healed.range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil
                    }
                }

                isSleepDisabled = sleepDisabledNow || activeTimerAlive

                if !isSleepDisabled && !activeTimerAlive {
                    endDate = nil
                    defaults.removeObject(forKey: endDateKey)
                    defaults.removeObject(forKey: totalDurationKey)
                }

                if let authValidUntil, authValidUntil <= Date() {
                    self.authValidUntil = nil
                    defaults.removeObject(forKey: authValidUntilKey)
                }

                if probe {
                    passwordlessReady = await CommandRunner.canRunPasswordlessSudo()
                }
            } catch {
                errorMessage = "无法读取电源状态"
            }
        }
    }

    func installPasswordless() {
        isWorking = true
        errorMessage = nil
        didJustExpire = false

        Task {
            do {
                try await PasswordlessSetup.install()
                let validUntil = Date().addingTimeInterval(Self.authCacheWindow)
                authValidUntil = validUntil
                defaults.set(validUntil, forKey: authValidUntilKey)
                passwordlessReady = await CommandRunner.canRunPasswordlessSudo()
            } catch {
                if let commandError = error as? CommandError, commandError.isCancelled {
                    // 已取消
                } else {
                    errorMessage = "启用失败：\(error.localizedDescription)"
                }
            }
            isWorking = false
        }
    }

    private func errorText(for error: Error, action: String) -> String {
        if let commandError = error as? CommandError, commandError.isPasswordRequired {
            passwordlessReady = false
            return "\(action)：请先完成首次授权"
        }
        return "\(action)：\(error.localizedDescription)"
    }

    private func updateAppNapActivity() {
        if isSleepDisabled {
            if appNapActivity == nil {
                appNapActivity = ProcessInfo.processInfo.beginActivity(
                    options: [.userInitiatedAllowingIdleSystemSleep],
                    reason: "LidAwake active clamshell timer"
                )
            }
        } else if let activity = appNapActivity {
            ProcessInfo.processInfo.endActivity(activity)
            appNapActivity = nil
        }
    }

    private func startTicker() {
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if let authValidUntil = self.authValidUntil, authValidUntil <= Date() {
                    self.authValidUntil = nil
                    self.defaults.removeObject(forKey: self.authValidUntilKey)
                }
                if let endDate = self.endDate {
                    if endDate <= Date() {
                        self.didJustExpire = true
                        self.refreshPowerState(probe: false)
                    } else {
                        self.objectWillChange.send()
                    }
                }
            }
        }
    }
}

private enum BiometricAuthenticator {
    static func authenticate(reason: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let context = LAContext()
            context.localizedFallbackTitle = "使用密码"

            var authError: NSError?
            guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
                let msg = authError?.localizedDescription ?? "无法发起身份验证"
                continuation.resume(throwing: CommandError(message: msg))
                return
            }

            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
                if success {
                    continuation.resume()
                    return
                }
                if let laError = error as? LAError {
                    switch laError.code {
                    case .userCancel, .appCancel, .systemCancel:
                        continuation.resume(throwing: CommandError(message: "已取消", isCancelled: true))
                        return
                    default:
                        break
                    }
                }
                let msg = error?.localizedDescription ?? "验证未通过"
                continuation.resume(throwing: CommandError(message: msg))
            }
        }
    }
}

private struct TimerRecord: Codable {
    let token: String
    let endEpoch: Double
    let totalDuration: Double
}

private enum PrivilegedPowerControl {
    static let stateDirectory = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("LidAwake", isDirectory: true)
    static var tokenURL: URL {
        stateDirectory.appendingPathComponent("timer-token")
    }
    static var stateRecordURL: URL {
        stateDirectory.appendingPathComponent("timer-state.json")
    }
    static var timerPIDURL: URL {
        stateDirectory.appendingPathComponent("timer-pid")
    }
    static var guardPIDURL: URL {
        stateDirectory.appendingPathComponent("timer-guard-pid")
    }

    static func activeTimerRecord() -> TimerRecord? {
        guard let data = try? Data(contentsOf: stateRecordURL),
              let record = try? JSONDecoder().decode(TimerRecord.self, from: data),
              record.endEpoch > Date().timeIntervalSince1970,
              let tokenData = try? Data(contentsOf: tokenURL),
              String(decoding: tokenData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) == record.token,
              hasActiveTimerProcess() else {
            return nil
        }
        return record
    }

    static func hasActiveTimerProcess() -> Bool {
        guard let tokenData = try? Data(contentsOf: tokenURL),
              !String(decoding: tokenData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let pidData = try? Data(contentsOf: timerPIDURL),
              let pid = Int32(String(decoding: pidData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)),
              pid > 1,
              kill(pid, 0) == 0 else {
            return false
        }
        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: "/bin/ps")
        proc.arguments = ["-p", "\(pid)", "-o", "comm="]
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            let comm = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return comm.contains("caffeinate")
        } catch {
            return false
        }
    }

    static func prepareToken(seconds: Int) throws -> String {
        cancelExistingTimer()
        try FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        let token = UUID().uuidString.lowercased()
        try Data(token.utf8).write(to: tokenURL, options: .atomic)
        let record = TimerRecord(
            token: token,
            endEpoch: Date().timeIntervalSince1970 + Double(seconds),
            totalDuration: Double(seconds)
        )
        if let encoded = try? JSONEncoder().encode(record) {
            try? encoded.write(to: stateRecordURL, options: .atomic)
        }
        return token
    }

    static func cancelExistingTimer() {
        let prevToken = (try? Data(contentsOf: tokenURL)).map {
            String(decoding: $0, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        } ?? ""
        try? FileManager.default.removeItem(at: tokenURL)
        try? FileManager.default.removeItem(at: stateRecordURL)
        CommandRunner.terminateRecordedCaffeinate(
            pidPath: timerPIDURL.path,
            guardPIDPath: guardPIDURL.path,
            expectedToken: prevToken
        )
    }

    static func start(for seconds: Int) async throws {
        let token = try prepareToken(seconds: seconds)

        do {
            try await CommandRunner.runSudo(executable: "/usr/bin/pmset", arguments: ["-a", "disablesleep", "1"])
        } catch {
            cancelExistingTimer()
            throw error
        }

        do {
            try CommandRunner.spawnTimer(
                seconds: seconds,
                token: token,
                tokenPath: tokenURL.path,
                statePath: stateRecordURL.path,
                pidPath: timerPIDURL.path,
                guardPIDPath: guardPIDURL.path
            )
        } catch {
            cancelExistingTimer()
            try? await CommandRunner.runSudo(executable: "/usr/bin/pmset", arguments: ["-a", "disablesleep", "0"])
            throw error
        }
    }

    static func stop() async throws {
        // 先保存原 token 快照，若后续 pmset 恢复失败可回写以免丢失自动恢复状态
        let savedToken = try? Data(contentsOf: tokenURL)
        let savedRecord = try? Data(contentsOf: stateRecordURL)
        try? FileManager.default.removeItem(at: tokenURL)
        do {
            try await CommandRunner.runSudo(executable: "/usr/bin/pmset", arguments: ["-a", "disablesleep", "0"])
            cancelExistingTimer()
        } catch {
            if let savedToken {
                try? savedToken.write(to: tokenURL, options: .atomic)
            }
            if let savedRecord {
                try? savedRecord.write(to: stateRecordURL, options: .atomic)
            }
            throw error
        }
    }
}

@MainActor
private enum UpdatePrompt {
    static func show() {
        let alert = NSAlert()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "未知"
        alert.messageText = "别睡 v\(version)"
        alert.informativeText = "macOS 合盖防休眠工具。\n支持定时自动恢复、Touch ID 与防断网保护。"
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}

@MainActor
private enum ExitPrompt {
    static func request(isProtectionActive: Bool) {
        if !isProtectionActive {
            NSApp.terminate(nil)
            return
        }
        let alert = NSAlert()
        alert.messageText = "退出“别睡”？"
        alert.informativeText = "后台将继续计时，到期自动恢复休眠。"
        alert.addButton(withTitle: "退出")
        alert.addButton(withTitle: "取消")

        if alert.runModal() == .alertFirstButtonReturn {
            NSApp.terminate(nil)
        }
    }
}

private enum PasswordlessSetup {
    private static func sudoersInstallSnippet() throws -> String {
        let userName = NSUserName()
        guard userName.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else {
            throw CommandError(message: "用户名含特殊字符，请运行 Scripts/install-passwordless.zsh")
        }
        let rule = "\(userName) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -a disablesleep 0"
        return "T=$(/usr/bin/mktemp /tmp/lidawake-sudoers.XXXXXX); printf '%s\\n' '\(rule)' > $T && /usr/sbin/visudo -cf $T && /usr/bin/install -o root -g wheel -m 0440 $T /etc/sudoers.d/lidawake && /bin/rm -f $T"
    }

    static func install() async throws {
        let shellCommand = try sudoersInstallSnippet()
        try await runAdminShell(
            shellCommand,
            prompt: "“别睡”需要配置一次性免密授权。"
        )
    }

    static func installAndStart(seconds: Int) async throws {
        let token = try PrivilegedPowerControl.prepareToken(seconds: seconds)
        let shellCommand = try sudoersInstallSnippet() + " && /usr/bin/pmset -a disablesleep 1"
        do {
            try await runAdminShell(
                shellCommand,
                prompt: "“别睡”需要完成首次授权并开启合盖不休眠。"
            )
            do {
                try CommandRunner.spawnTimer(
                    seconds: seconds,
                    token: token,
                    tokenPath: PrivilegedPowerControl.tokenURL.path,
                    statePath: PrivilegedPowerControl.stateRecordURL.path,
                    pidPath: PrivilegedPowerControl.timerPIDURL.path,
                    guardPIDPath: PrivilegedPowerControl.guardPIDURL.path
                )
            } catch {
                try? await CommandRunner.runSudo(executable: "/usr/bin/pmset", arguments: ["-a", "disablesleep", "0"])
                throw error
            }
        } catch {
            PrivilegedPowerControl.cancelExistingTimer()
            throw error
        }
    }

    static func installAndStop() async throws {
        let shellCommand = try sudoersInstallSnippet() + " && /usr/bin/pmset -a disablesleep 0"
        try await runAdminShell(
            shellCommand,
            prompt: "“别睡”需要完成首次授权并恢复休眠。"
        )
        PrivilegedPowerControl.cancelExistingTimer()
    }

    private static func runAdminShell(_ shellCommand: String, prompt: String) async throws {
        let escaped = shellCommand
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with administrator privileges with prompt \"\(prompt)\""

        do {
            try await CommandRunner.runOSAScript(source)
        } catch {
            let text = error.localizedDescription
            if text.localizedCaseInsensitiveContains("user canceled") || text.contains("(-128)") {
                throw CommandError(message: "已取消", isCancelled: true)
            }
            throw error
        }
    }
}

private enum CommandRunner {
    static func canRunPasswordlessSudo() async -> Bool {
        do {
            try await runSudoCheck(arguments: ["/usr/bin/pmset", "-a", "disablesleep", "1"])
            try await runSudoCheck(arguments: ["/usr/bin/pmset", "-a", "disablesleep", "0"])
            return true
        } catch {
            return false
        }
    }

    private static func runSudoCheck(arguments: [String]) async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
                process.arguments = ["-n", "-l"] + arguments
                process.standardOutput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice

                process.terminationHandler = { process in
                    if process.terminationStatus == 0 {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: CommandError(message: "sudoers not configured"))
                    }
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    static func runSudo(executable: String, arguments: [String]) async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let outputPipe = Pipe()
                let errorPipe = Pipe()

                process.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
                process.arguments = ["-n", executable] + arguments
                process.standardOutput = outputPipe
                process.standardError = errorPipe

                process.terminationHandler = { process in
                    let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                    let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(decoding: outputData, as: UTF8.self)
                    let error = String(decoding: errorData, as: UTF8.self)

                    if process.terminationStatus == 0 {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: CommandError(message: error.isEmpty ? output : error))
                    }
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    static func spawnTimer(seconds: Int, token: String, tokenPath: String, statePath: String, pidPath: String, guardPIDPath: String) throws {
        let qTokenPath = shellQuote(tokenPath)
        let qStatePath = shellQuote(statePath)
        let qToken = shellQuote(token)
        let qPIDPath = shellQuote(pidPath)
        let qGuardPIDPath = shellQuote(guardPIDPath)
        let script = """
        trap '' HUP
        # TOKEN=\(qToken)
        printf '%s\\n' "$$" > \(qGuardPIDPath)
        /usr/bin/caffeinate -i -m -s -t \(seconds) </dev/null >/dev/null 2>&1 &
        CAF_PID=$!
        printf '%s\\n' "$CAF_PID" > \(qPIDPath)
        while /bin/kill -0 "$CAF_PID" 2>/dev/null; do
            if [ "$(/bin/cat \(qTokenPath) 2>/dev/null)" != \(qToken) ]; then
                /bin/kill -TERM "$CAF_PID" 2>/dev/null || true
                exit 0
            fi
            if ! /usr/bin/pmset -g 2>/dev/null | /usr/bin/grep -Eq 'SleepDisabled[[:space:]]+1'; then
                if [ "$(/bin/cat \(qTokenPath) 2>/dev/null)" = \(qToken) ]; then
                    /usr/bin/sudo -n /usr/bin/pmset -a disablesleep 1 >/dev/null 2>&1 || true
                fi
            fi
            /bin/sleep 1
        done
        wait "$CAF_PID" 2>/dev/null || true
        for _retry in 1 2 3; do
            if [ "$(/bin/cat \(qTokenPath) 2>/dev/null)" != \(qToken) ]; then
                exit 0
            fi
            if /usr/bin/sudo -n /usr/bin/pmset -a disablesleep 0 >/dev/null 2>&1; then
                if [ "$(/bin/cat \(qTokenPath) 2>/dev/null)" = \(qToken) ]; then
                    /bin/rm -f \(qTokenPath) \(qStatePath) \(qPIDPath) \(qGuardPIDPath)
                fi
                exit 0
            fi
            /bin/sleep 1
        done
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    static func terminateRecordedCaffeinate(pidPath: String, guardPIDPath: String, expectedToken: String) {
        let qPIDPath = shellQuote(pidPath)
        let qGuardPIDPath = shellQuote(guardPIDPath)
        let qExpectedToken = shellQuote(expectedToken)
        let cleanupScript = """
        TOK=\(qExpectedToken)
        if [ -f \(qGuardPIDPath) ]; then
            GP="$(/bin/cat \(qGuardPIDPath) 2>/dev/null)"
            if [ -n "$TOK" ]; then
                case "$(/bin/ps -p "$GP" -o args= 2>/dev/null)" in
                    *"$TOK"*) /bin/kill -TERM "$GP" 2>/dev/null || true ;;
                esac
            fi
            /bin/rm -f \(qGuardPIDPath)
        fi
        if [ -f \(qPIDPath) ]; then
            P="$(/bin/cat \(qPIDPath) 2>/dev/null)"
            case "$(/bin/ps -p "$P" -o args= 2>/dev/null)" in
                *"caffeinate -i -m -s -t"*) /bin/kill -TERM "$P" 2>/dev/null || true ;;
            esac
            /bin/rm -f \(qPIDPath)
        fi
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", cleanupScript]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
        process.waitUntilExit()
    }

    static func runOSAScript(_ source: String) async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let outputPipe = Pipe()
                let errorPipe = Pipe()

                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", source]
                process.standardOutput = outputPipe
                process.standardError = errorPipe

                process.terminationHandler = { process in
                    let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                    let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(decoding: outputData, as: UTF8.self)
                    let error = String(decoding: errorData, as: UTF8.self)

                    if process.terminationStatus == 0 {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: CommandError(message: error.isEmpty ? output : error))
                    }
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    static func output(executable: String, arguments: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let outputPipe = Pipe()
                let errorPipe = Pipe()

                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                process.standardOutput = outputPipe
                process.standardError = errorPipe

                process.terminationHandler = { process in
                    let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                    let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(decoding: outputData, as: UTF8.self)
                    let error = String(decoding: errorData, as: UTF8.self)

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: output)
                    } else {
                        continuation.resume(throwing: CommandError(message: error.isEmpty ? output : error))
                    }
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

private struct CommandError: LocalizedError {
    let message: String
    var isCancelled = false

    var isPasswordRequired: Bool {
        message.localizedCaseInsensitiveContains("password is required")
    }

    var errorDescription: String? {
        message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "系统命令执行失败。"
            : message.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
