import SwiftUI
import AVFoundation
import UserNotifications

struct Phrase: Decodable, Identifiable, Hashable {
    let ar, nikud, he, translit, audio, latin, keys: String
    var id: String { audio }
}

struct Topic: Decodable, Identifiable, Hashable {
    let id, name: String
    let items: [Phrase]
    var icon: String { Topic.icons[id] ?? "💬" }
    static let icons = ["greet": "👋", "polite": "🙏", "rest": "🍽️", "shuk": "🛒", "taxi": "🚕", "health": "🩺", "nums": "🔢", "time": "📅",
                        "qs": "❓", "home": "🏠", "feel": "💛", "dict": "📖", "s_rest": "🥙", "s_taxi": "🚌", "s_doc": "💊", "s_shuk": "🧺",
                        "s_intro": "🤝", "s_fam": "👪", "s_work": "💼", "s_phone": "📱", "s_hotel": "🏨", "s_emerg": "🚨", "s_bank": "🏦",
                        "s_weather": "⛅", "s_holiday": "🎉", "s_ask": "💬", "s_faq": "🗺️"]
    /// נושאים של משפטים שלמים מתחילים ב-s_
    var sentences: Bool { id.hasPrefix("s_") }
}

final class Store: ObservableObject {
    let topics: [Topic]
    let all: [Phrase]
    @Published var saved: [String] { didSet { UserDefaults.standard.set(saved, forKey: "saved") } }
    @Published var heard: Set<String> { didSet { UserDefaults.standard.set(Array(heard), forKey: "heard") } }
    @Published var slow = false
    @Published var playing = ""
    private var player: AVAudioPlayer?

    init() {
        let url = Bundle.main.url(forResource: "data", withExtension: "json")
        let list = url.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([Topic].self, from: $0) } ?? []
        topics = list
        // אותו ביטוי מופיע בשני נושאים; ברשימה הכללית פעם אחת
        var ids = Set<String>()
        all = list.flatMap(\.items).filter { ids.insert($0.id).inserted }
        saved = UserDefaults.standard.stringArray(forKey: "saved") ?? []
        heard = Set(UserDefaults.standard.stringArray(forKey: "heard") ?? [])
        // נשמע גם כשהטלפון על שקט, כי לחצו על "להשמיע"
        try? AVAudioSession.sharedInstance().setCategory(.playback)
    }

    func play(_ p: Phrase) {
        guard let url = Bundle.main.url(forResource: p.audio, withExtension: "mp3", subdirectory: "audio"),
              let sound = try? AVAudioPlayer(contentsOf: url) else { return }
        sound.enableRate = true
        sound.rate = slow ? 0.65 : 1
        sound.play()
        player = sound
        playing = p.id
        heard.insert(p.id)
    }

    func toggle(_ p: Phrase) {
        if let i = saved.firstIndex(of: p.id) { saved.remove(at: i) } else { saved.insert(p.id, at: 0) }
    }

    var savedPhrases: [Phrase] { saved.compactMap { id in all.first { $0.id == id } } }

    func today(offset: Int = 0) -> Phrase? {
        let day = (Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) + offset
        let pool = topics.filter(\.sentences).flatMap(\.items)
        return pool.isEmpty ? nil : pool[day % pool.count]
    }

    /// המשפט של היום בבוקר, 14 יום קדימה
    func daily(_ on: Bool, done: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard on else { return done(false) }
        center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async {
                done(ok)
                if ok { self.schedule() }
            }
        }
    }

    func schedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard UserDefaults.standard.bool(forKey: "daily") else { return }
        let cal = Calendar.current
        for i in 1...14 {
            guard let day = cal.date(byAdding: .day, value: i, to: Date()), let p = today(offset: i) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = 9
            let content = UNMutableNotificationContent()
            content.title = "המשפט של היום: \(p.translit)"
            content.body = p.he
            content.sound = .default
            center.add(UNNotificationRequest(identifier: "d\(i)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }
}
