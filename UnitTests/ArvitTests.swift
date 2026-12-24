import XCTest
@testable import Arvit

final class ArvitTests: XCTestCase {
    private let keys = ["saved", "heard"]
    override func setUp() { keys.forEach(UserDefaults.standard.removeObject(forKey:)) }
    override func tearDown() { keys.forEach(UserDefaults.standard.removeObject(forKey:)) }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testEveryPhraseHasTextAndAudio() {
        let store = Store()
        XCTAssertEqual(store.topics.count, 27)
        XCTAssertGreaterThan(store.all.count, 1000)
        let bad = store.all.filter {
            $0.he.isEmpty || $0.ar.isEmpty || $0.translit.isEmpty ||
            Bundle.main.url(forResource: $0.audio, withExtension: "mp3", subdirectory: "audio") == nil
        }
        XCTAssertEqual(bad.map(\.he), [])
    }

    func testPhraseIdsAreUnique() {
        // מזהה כפול שובר את רשימת החיפוש, ואי אפשר להגיע ל"שמעתם הכול"
        let store = Store()
        XCTAssertEqual(Set(store.all.map(\.id)).count, store.all.count)
    }

    func testFavoritesNewestFirstAndSaved() {
        let store = Store()
        let (a, b) = (store.all[0], store.all[1])
        store.toggle(a)
        store.toggle(b)
        XCTAssertEqual(Store().savedPhrases.map(\.id), [b.id, a.id])
        store.toggle(a)
        XCTAssertEqual(Store().savedPhrases.map(\.id), [b.id])
    }

    func testPlayRemembersHeard() {
        let store = Store()
        let p = store.all[0]
        store.play(p)
        store.play(p)
        XCTAssertEqual(store.playing, p.id)
        XCTAssertEqual(Store().heard, [p.id])
    }

    func testPhraseOfTheDayIsASentenceAndChanges() {
        let store = Store()
        let sentences = store.topics.filter(\.sentences).flatMap(\.items)
        let week = (0..<14).compactMap { store.today(offset: $0) }
        XCTAssertEqual(Set(week.map(\.id)).count, 14)
        XCTAssertTrue(week.allSatisfy(sentences.contains))
        XCTAssertEqual(store.today(offset: sentences.count), store.today())
    }
}
