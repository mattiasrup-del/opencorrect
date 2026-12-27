import ApplicationServices
import SwiftUI

enum Links {
    static let source = URL(string: "https://github.com/mattiasrup-del/opencorrect")!
    /// Buy Me a Coffee page. Set to nil in a fork to hide the button and menu item.
    static let coffee = URL(string: "https://buymeacoffee.com/MRuprecht")
    static let accessibility = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev" }
}

/// Shown at launch until Accessibility access is on, so the system prompt doesn't come out of nowhere.
struct WelcomeView: View {
    @State var trusted = AXIsProcessTrusted()
    var done: () -> Void = {}
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: trusted ? "checkmark.circle.fill" : "pencil.and.scribble").font(.system(size: 34)).foregroundStyle(Color.accentColor)
            Text(trusted ? "You're all set" : "OpenCorrect needs Accessibility access").font(.system(size: 22, weight: .semibold))
            if trusted {
                Text("Start typing in any app. Mistakes get underlined, and the ones you repeat turn into practice. OpenCorrect lives in the menu bar.")
                Button("Done", action: done).keyboardShortcut(.defaultAction)
            } else {
                Text("That's how macOS lets an app read the text box you're typing in and put a fix into it. It's a powerful permission, so here is what OpenCorrect does with it:")
                VStack(alignment: .leading, spacing: 8) {
                    point("lock", "Your writing is checked on this Mac. OpenCorrect never connects to the internet.")
                    point("eye.slash", "It skips password fields and search boxes, and stays out of terminals, code editors and password managers it knows.")
                    point("internaldrive", "It saves your mistakes and the sentence around them in one file on this Mac. You can turn the sentences off or erase it all in Settings.")
                }
                Button("Turn on Accessibility access") {
                    // the prompt is also what adds OpenCorrect to the list in System Settings
                    AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
                    NSWorkspace.shared.open(Links.accessibility)
                }.keyboardShortcut(.defaultAction)
                Text("Already on, but still seeing this after an update? Select OpenCorrect in that list, remove it with the minus button, then click the button above again.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true).padding(28).frame(width: 460, alignment: .leading)
        .onReceive(tick) { _ in trusted = AXIsProcessTrusted() }
    }
    private func point(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) { Image(systemName: icon).frame(width: 18).foregroundStyle(.secondary); Text(text) }
    }
}
