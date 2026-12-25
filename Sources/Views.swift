import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var tab = Int(UserDefaults.standard.string(forKey: "tab") ?? "") ?? 0
    @State private var guide = false

    var body: some View {
        TabView(selection: $tab) {
            LearnView(guide: $guide).tabItem { Label("ללמוד", systemImage: "bubble.left.and.bubble.right.fill") }.tag(0)
            QuizView().tabItem { Label("לתרגל", systemImage: "ear") }.tag(1)
            SavedView().tabItem { Label("שלי", systemImage: "star.fill") }.tag(2)
        }
        .fullScreenCover(isPresented: $guide) { GuideView { seenGuide = true; guide = false }.environment(\.layoutDirection, .rightToLeft) }
        .onAppear {
            if !seenGuide { guide = true }
            store.schedule()
        }
    }
}

struct PhraseCard: View {
    @EnvironmentObject private var store: Store
    let phrase: Phrase
    var body: some View {
        let on = store.saved.contains(phrase.id)
        VStack(alignment: .leading, spacing: 4) {
            Text(phrase.ar).font(.system(size: 28, weight: .bold)).foregroundStyle(Color.vioText)
            Text(phrase.translit).font(.title3.weight(.heavy))
            Text(phrase.nikud).font(.body)
            Text(phrase.latin).font(.footnote).foregroundStyle(.secondary)
            Text(phrase.he).font(.body.weight(.semibold)).foregroundStyle(.secondary)
            HStack {
                Button { store.play(phrase) } label: { Label("להשמיע", systemImage: "play.fill").frame(maxWidth: .infinity, minHeight: 30) }
                    .buttonStyle(.borderedProminent).tint(.vio)
                Button { store.toggle(phrase) } label: { Image(systemName: on ? "star.fill" : "star").frame(width: 44, height: 30) }
                    .buttonStyle(.bordered).accessibilityLabel(on ? "להסיר מהמועדפים" : "לשמור למועדפים")
            }
            .padding(.top, 6)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.box, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(store.playing == phrase.id ? Color.sun : .clear, lineWidth: 4))
    }
}

struct LearnView: View {
    @EnvironmentObject private var store: Store
    @Binding var guide: Bool
    @State private var query = ""
    @State private var path: [Topic] = []
    private let colors: [Color] = [.vio, .pink, Color(red: 0.07, green: 0.34, blue: 0.79), Color(red: 0.04, green: 0.49, blue: 0.24), Color(red: 0.76, green: 0.33, blue: 0)]

    private var found: [Phrase] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count > 1 else { return [] }
        return Array(store.all.filter { $0.he.contains(q) || $0.translit.contains(q) || $0.keys.contains(q) || $0.ar.contains(q) }.prefix(60))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if !query.isEmpty {
                        ForEach(found) { PhraseCard(phrase: $0) }
                        if found.isEmpty && query.trimmingCharacters(in: .whitespaces).count > 1 { Text("לא נמצא. נסו מילה אחרת בעברית.").foregroundStyle(.secondary) }
                    } else {
                        if let p = store.today() {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("המשפט של היום").font(.headline).foregroundStyle(Color.pink)
                                PhraseCard(phrase: p)
                            }
                        }
                        section("מילים וביטויים", store.topics.filter { !$0.sentences })
                        section("משפטים שלמים", store.topics.filter(\.sentences))
                    }
                }
                .padding(14)
            }
            .background(Color.bg)
            .navigationTitle("ערבית מדוברת")
            .searchable(text: $query, prompt: "איך אומרים…")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { guide = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("הדרכה") }
                ToolbarItem(placement: .topBarTrailing) { Toggle(isOn: Binding(get: { store.slow }, set: { store.slow = $0 })) { Text("לאט") }.toggleStyle(.button) }
            }
            .navigationDestination(for: Topic.self) { t in
                ScrollView { LazyVStack(spacing: 12) { ForEach(t.items) { PhraseCard(phrase: $0) } }.padding(14) }
                    .background(Color.bg)
                    .navigationTitle(t.name)
                    .navigationBarTitleDisplayMode(.inline)
            }
            .onAppear {
                if UserDefaults.standard.string(forKey: "shot") == "topic", path.isEmpty, let t = store.topics.first { path = [t] }
            }
        }
    }

    private func section(_ title: String, _ list: [Topic]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title2.weight(.heavy))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, t in
                    NavigationLink(value: t) {
                        VStack(spacing: 6) {
                            Text(t.icon).font(.system(size: 34))
                            Text(t.name).font(.subheadline.weight(.heavy)).multilineTextAlignment(.center)
                            ProgressView(value: Double(t.items.filter { store.heard.contains($0.id) }.count), total: Double(max(t.items.count, 1))).tint(.sun)
                        }
                        .foregroundStyle(.white)
                        .padding(12)
                        .frame(maxWidth: .infinity, minHeight: 130)
                        .background(colors[i % colors.count], in: RoundedRectangle(cornerRadius: 22))
                    }
                }
            }
        }
    }
}

/// משחק האוזן: שומעים בערבית ובוחרים מה זה אומר
struct QuizView: View {
    @EnvironmentObject private var store: Store
    @State private var topic = "greet"
    @State private var question: Phrase?
    @State private var options: [Phrase] = []
    @State private var chosen: String?
    @State private var score = 0
    @State private var count = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("נושא", selection: $topic) {
                        ForEach(store.topics) { Text("\($0.icon) \($0.name)").tag($0.id) }
                        if store.savedPhrases.count >= 4 { Text("⭐ המועדפים שלי").tag("saved") }
                    }
                    .pickerStyle(.menu)
                    Text("\(score) נכונות מתוך \(count)").font(.headline)
                    Button { if let q = question { store.play(q) } } label: {
                        Image(systemName: "ear.fill").font(.system(size: 56)).foregroundStyle(.white)
                            .frame(width: 140, height: 140).background(Color.pink, in: Circle())
                    }
                    .accessibilityLabel("להשמיע שוב")
                    Text("מה שמעתם?").font(.title2.weight(.heavy))
                    ForEach(options) { o in
                        Button { answer(o) } label: {
                            Text(o.he).font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 52)
                                .foregroundStyle(tone(o) == .box ? Color.primary : .white)
                                .background(tone(o), in: RoundedRectangle(cornerRadius: 18))
                        }
                    }
                    if chosen != nil, let q = question {
                        Text("\(q.ar)\n\(q.translit)").font(.title2.weight(.bold)).foregroundStyle(Color.vioText).multilineTextAlignment(.center)
                        Button { next(play: true) } label: { Text("הבא").font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 40) }
                            .buttonStyle(.borderedProminent).tint(.vio)
                    }
                }
                .padding(18)
            }
            .background(Color.bg)
            .navigationTitle("משחק האוזן")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { if question == nil { next(play: false) } }
        .onChange(of: topic) { score = 0; count = 0; next(play: true) }
    }

    private func tone(_ o: Phrase) -> Color {
        guard let chosen, let q = question else { return .box }
        if o.id == q.id { return Color(red: 0.04, green: 0.49, blue: 0.24) }
        return o.id == chosen ? Color(red: 0.76, green: 0.08, blue: 0.18) : .box
    }

    private func next(play: Bool) {
        let pool = topic == "saved" ? store.savedPhrases : (store.topics.first { $0.id == topic }?.items ?? [])
        guard let q = pool.filter({ $0.id != question?.id }).randomElement() else { return }
        var others: [Phrase] = []
        for p in pool.shuffled() where p.he != q.he && !others.contains(where: { $0.he == p.he }) {
            others.append(p)
            if others.count == 3 { break }
        }
        question = q
        options = (others + [q]).shuffled()
        chosen = nil
        if play { store.play(q) }
    }

    private func answer(_ o: Phrase) {
        guard chosen == nil, let q = question else { return }
        chosen = o.id
        count += 1
        if o.id == q.id { score += 1 }
        UINotificationFeedbackGenerator().notificationOccurred(o.id == q.id ? .success : .error)
    }
}

struct SavedView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("daily") private var daily = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    Toggle("משפט חדש כל בוקר בתשע", isOn: Binding(get: { daily }, set: { on in store.daily(on) { daily = $0; store.schedule() } }))
                        .padding(14).background(Color.box, in: RoundedRectangle(cornerRadius: 16))
                    Text("שמעתם \(store.heard.count) מתוך \(store.all.count) ביטויים").font(.headline)
                    if store.saved.isEmpty { Text("לוחצים על הכוכב ליד ביטוי, והוא יופיע כאן.").foregroundStyle(.secondary).padding(.top, 20) }
                    ForEach(store.savedPhrases) { PhraseCard(phrase: $0) }
                    Text("חלק ממיזם הכלים של גילעד רחמים. בחינם, בלי הגבלה, בלי הרשמה, בלי פרסומות.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, 20)
                }
                .padding(14)
            }
            .background(Color.bg)
            .navigationTitle("שלי")
        }
    }
}

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0
    private let pages = [("👋", "מַרְחַבָּא!", "ערבית מדוברת עם כתיב בעברית והקלטות. גם בלי אינטרנט."),
                         ("▶️", "לוחצים ושומעים", "בוחרים נושא או מחפשים בעברית. \"לאט\" משמיע לאט יותר."),
                         ("👂", "משחק האוזן", "שומעים ומנחשים. כוכב שומר ביטוי לאחר כך.")]
    var body: some View {
        ZStack {
            LinearGradient(colors: [.vio, .pink], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 28) {
                HStack { Spacer(); Button("דלג", action: done).font(.headline) }
                Spacer()
                Text(pages[page].0).font(.system(size: 90))
                Text(pages[page].1).font(.largeTitle.weight(.heavy))
                Text(pages[page].2).font(.title3).multilineTextAlignment(.center)
                Spacer()
                Button { if page < pages.count - 1 { withAnimation { page += 1 } } else { done() } } label: {
                    Text(page < pages.count - 1 ? "הבא" : "להתחיל").font(.title3.weight(.bold)).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Color(red: 0.23, green: 0.05, blue: 0.56)).background(Color.sun, in: Capsule())
                }
            }
            .foregroundStyle(.white)
            .padding(28)
        }
    }
}
