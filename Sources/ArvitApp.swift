import SwiftUI

extension Color {
    static func dyn(_ light: UInt, _ dark: UInt) -> Color {
        Color(uiColor: UIColor { t in
            let h = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
        })
    }
    static let vio = dyn(0x3B0D8F, 0x5B2BC4)
    static let vioText = dyn(0x3B0D8F, 0xC7B0FF)
    static let pink = Color(red: 0.82, green: 0.06, blue: 0.43)
    static let sun = Color(red: 1, green: 0.82, blue: 0.25)
    static let bg = dyn(0xF4EEFF, 0x120B22)
    static let box = dyn(0xFFFFFF, 0x221739)
}

@main
struct ArvitApp: App {
    @StateObject private var store = Store()
    #if DEBUG
    // בדיקות UI: מתחילים ממצב נקי
    init() {
        guard ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(.vioText)
        }
    }
}
