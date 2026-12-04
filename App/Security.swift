import LocalAuthentication
import SwiftUI
import UIKit

// MARK: How long a sign-in lasts

/// How long a sign-in stays valid on this device: 1, 3, 7 or 30 days (the default).
///
/// The portal's session token lasts 30 days (lib/auth/session.ts, SESSION_TTL_DAYS), so 30 is
/// the longest a sign-in can last. The shorter lengths are kept by the app: the clock starts at
/// each sign-in, and the app signs out at launch or on returning to the foreground once the
/// chosen length has passed. The choice is a device setting and outlives sign-out.
enum SessionPolicy {
  static let choices = [1, 3, 7, 30]
  static let defaultDays = 30
  static let daysKey = "sessionDays"
  static let startedKey = "sessionStarted"

  static func days(_ defaults: UserDefaults = .standard) -> Int {
    let saved = defaults.integer(forKey: daysKey)
    return choices.contains(saved) ? saved : defaultDays
  }
  static func setDays(_ days: Int, _ defaults: UserDefaults = .standard) {
    defaults.set(choices.contains(days) ? days : defaultDays, forKey: daysKey)
  }
  /// When the current sign-in started.
  static func started(_ defaults: UserDefaults = .standard) -> Date? {
    defaults.object(forKey: startedKey) as? Date
  }
  static func begin(at date: Date = Date(), _ defaults: UserDefaults = .standard) {
    defaults.set(date, forKey: startedKey)
  }
  static func end(_ defaults: UserDefaults = .standard) {
    defaults.removeObject(forKey: startedKey)
  }
  /// When the current sign-in ends, or nil if no sign-in has been recorded.
  static func expiresAt(_ defaults: UserDefaults = .standard) -> Date? {
    started(defaults).map { $0.addingTimeInterval(TimeInterval(days(defaults)) * 86_400) }
  }
  static func isExpired(now: Date = Date(), _ defaults: UserDefaults = .standard) -> Bool {
    guard let end = expiresAt(defaults) else { return false }
    return now >= end
  }
  static func label(_ days: Int) -> String { days == 1 ? "1 day" : "\(days) days" }
}

// MARK: Face ID

/// Face ID (or Touch ID / Optic ID) with the device passcode as the fallback.
enum Biometrics {
  /// The biometry this device has, whether or not it is set up. `.none` hides the setting.
  static var kind: LABiometryType {
    let context = LAContext()
    _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    return context.biometryType
  }
  /// True when a face or finger is enrolled, so the lock can be turned on.
  static var ready: Bool {
    LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
  }
  /// True when the device can check its owner at all (biometrics or passcode).
  static var canAuthenticate: Bool {
    LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
  }
  static var name: String {
    switch kind {
    case .touchID: return "Touch ID"
    case .opticID: return "Optic ID"
    default: return "Face ID"
    }
  }
  static var symbol: String {
    switch kind {
    case .touchID: return "touchid"
    case .opticID: return "opticid"
    default: return "faceid"
    }
  }
  static func authenticate(reason: String) async -> Bool {
    let context = LAContext()
    context.localizedCancelTitle = "Cancel"
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason))
      ?? false
  }
}

/// Puts the lock screen in its own window above everything else, so it also covers sheets
/// (a quiz, grading, a document) and the app-switcher snapshot, and the app keeps its place.
@MainActor final class LockWindow {
  static let shared = LockWindow()
  private var window: UIWindow?

  func show(_ store: Store) {
    guard window == nil else { return }
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard
      let scene = scenes.first(where: { $0.activationState == .foregroundActive })
        ?? scenes.first
    else { return }
    let window = UIWindow(windowScene: scene)
    window.windowLevel = .alert + 1
    let root = UIHostingController(
      rootView: LockView().environmentObject(store).tint(Theme.accent)
        .preferredColorScheme(store.colorScheme))
    window.rootViewController = root
    window.makeKeyAndVisible()
    self.window = window
  }

  func hide() {
    window?.isHidden = true
    window = nil
  }
}

/// Shown while the app is locked. Unlock with Face ID, or sign out.
struct LockView: View {
  @EnvironmentObject var store: Store
  var body: some View {
    VStack(spacing: 22) {
      Spacer()
      AcademyBrandHeader(appName: Theme.name)
      Image(systemName: Biometrics.symbol).font(.system(size: 54)).foregroundStyle(Theme.brand)
        .accessibilityHidden(true)
      Text("\(Theme.name) is locked").font(.title3.weight(.semibold))
      Button {
        Task { await store.unlock() }
      } label: {
        Label("Unlock with \(Biometrics.name)", systemImage: Biometrics.symbol)
          .font(.headline).frame(maxWidth: 360).padding(.vertical, 15)
          .foregroundStyle(.white)
          .background(Theme.brand, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("unlock")
      Spacer()
      Button("Sign out") { Task { await store.endSession(message: nil) } }
        .font(.subheadline).padding(.bottom, 24)
        .accessibilityIdentifier("lock-sign-out")
    }
    .padding(.horizontal, 24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.systemBackground).ignoresSafeArea())
  }
}

/// Account > Sign-in & security: the Face ID lock and how long a sign-in lasts.
struct SecuritySection: View {
  @EnvironmentObject var store: Store

  var body: some View {
    Section {
      if Biometrics.kind != .none {
        Toggle(
          isOn: Binding(
            get: { store.biometricLock },
            set: { on in Task { await store.setBiometricLock(on) } })
        ) {
          Label("Unlock with \(Biometrics.name)", systemImage: Biometrics.symbol)
        }
        .tint(Theme.brand)
        .disabled(!Biometrics.ready && !store.biometricLock)
        .accessibilityIdentifier("biometric-lock")
      }
      Picker(selection: $store.sessionDays) {
        ForEach(SessionPolicy.choices, id: \.self) { Text(SessionPolicy.label($0)).tag($0) }
      } label: {
        Label("Stay signed in", systemImage: "clock.badge.checkmark")
      }
      .pickerStyle(.menu)
      .accessibilityIdentifier("session-length")
    } header: {
      Text("Sign-in & security")
    } footer: {
      Text(footer)
    }
  }

  private var footer: String {
    var lines: [String] = []
    if Biometrics.kind != .none {
      lines.append(
        Biometrics.ready || store.biometricLock
          ? "\(Biometrics.name) is asked for when you open \(Theme.name) or come back to it."
          : "Set up \(Biometrics.name) in the Settings app to lock \(Theme.name) with it.")
    }
    if store.demo {
      lines.append("Sample mode is not a sign-in, so it does not end.")
    } else if let end = store.sessionEndsAt {
      lines.append(
        "You stay signed in until \(end.formatted(date: .abbreviated, time: .shortened)), then sign in again."
      )
    }
    return lines.joined(separator: " ")
  }
}
