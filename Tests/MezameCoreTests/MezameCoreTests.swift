import XCTest
@testable import MezameCore

final class MezameCoreTests: XCTestCase {
    private func book() throws -> ScenarioBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "scenarios", withExtension: "json"))
        return try ScenarioBook.decode(Data(contentsOf: url))
    }

    func testBundledScenariosAreComplete() throws {
        let b = try book()
        XCTAssertEqual(Set(b.scenarios.map(\.id)), Set(ScenarioID.allCases))
        XCTAssertEqual(b.totalEndings, 12)
        for s in b.scenarios {
            XCTAssertEqual(Set(s.endings.map(\.rank)), [0, 1, 2, 3], s.id.rawValue)
            XCTAssertEqual(s.cues.map(\.t), s.cues.map(\.t).sorted(), "cues must be in time order")
            XCTAssertLessThan(s.loopFrom, s.length)
        }
    }

    func testRankFollowsZones() {
        let z = [20.0, 45, 90]
        XCTAssertEqual(WakeJudge.rank(elapsed: 5, zones: z, snoozes: 0), 3)
        XCTAssertEqual(WakeJudge.rank(elapsed: 19.9, zones: z, snoozes: 0), 3)
        XCTAssertEqual(WakeJudge.rank(elapsed: 20, zones: z, snoozes: 0), 2)
        XCTAssertEqual(WakeJudge.rank(elapsed: 60, zones: z, snoozes: 0), 1)
        XCTAssertEqual(WakeJudge.rank(elapsed: 90, zones: z, snoozes: 0), 0)
        XCTAssertEqual(WakeJudge.rank(elapsed: 3000, zones: z, snoozes: 0), 0)
    }

    func testSnoozeCapsTheEnding() {
        let z = [20.0, 45, 90]
        XCTAssertEqual(WakeJudge.rank(elapsed: 3, zones: z, snoozes: 1), 1)
        XCTAssertEqual(WakeJudge.rank(elapsed: 120, zones: z, snoozes: 2), 0)
    }

    func testFateCountsDownToTheNextEnding() throws {
        let s = try XCTUnwrap(try book()[.dark])
        XCTAssertEqual(s.fate(elapsed: 17, snoozes: 0), ["あと三秒で、", "殴られる。"])
        XCTAssertEqual(s.fate(elapsed: 0, snoozes: 0).first, "あと二十秒で、")
        XCTAssertEqual(s.fate(elapsed: 33.2, snoozes: 0), ["あと十二秒で、", "泣かれる。"])
        XCTAssertEqual(s.fate(elapsed: 5, snoozes: 1), ["あと八十五秒で、", "魔王になる。"])
        XCTAssertEqual(s.fate(elapsed: 90, snoozes: 0), s.late)
        XCTAssertEqual([0.0, 20, 45, 90].map { s.stage(elapsed: $0, snoozes: 0) }, [0, 1, 2, 3])
    }

    /// The app is about waking: every story must call for it in words, on screen and by voice.
    func testEveryStoryCallsForAwakening() throws {
        for s in try book().scenarios {
            XCTAssertGreaterThanOrEqual(s.calls.filter { $0.contains("覚") }.count, 3, s.id.rawValue)
            XCTAssertTrue(s.cues.contains { $0.text.contains("覚") || $0.text.contains("起き") }, s.id.rawValue)
            XCTAssertEqual(Set(s.endings.map(\.alias)).count, 4)
        }
    }

    func testDramaLoopsItsLateSection() throws {
        let s = try XCTUnwrap(try book()[.dark])
        XCTAssertEqual(s.dramaTime(elapsed: 10), 10)
        XCTAssertEqual(s.dramaTime(elapsed: s.length), s.loopFrom, accuracy: 1e-9)
        let t = s.dramaTime(elapsed: s.length + 1000)
        XCTAssertGreaterThanOrEqual(t, s.loopFrom)
        XCTAssertLessThan(t, s.length)
    }

    func testSubtitlePicksTheLatestLine() throws {
        let s = try XCTUnwrap(try book()[.dark])
        XCTAssertNil(s.subtitle(at: 0).current)
        let line = s.subtitle(at: s.cues[3].t + 0.5)
        XCTAssertEqual(line.current, s.cues[3])
        XCTAssertEqual(line.previous, s.cues[2])
    }

    func testCollectionRecordsNewOnce() throws {
        let s = try XCTUnwrap(try book()[.hero])
        var c = EndingCollection()
        let e = try XCTUnwrap(s.ending(rank: 2))
        XCTAssertTrue(c.record(ending: e, scenario: .hero, at: Date(), elapsed: 30))
        XCTAssertFalse(c.record(ending: e, scenario: .hero, at: Date(), elapsed: 25))
        XCTAssertEqual(c.records[e.id]?.count, 2)
        XCTAssertEqual(c.records[e.id]?.bestElapsed, 25)
        XCTAssertEqual(c.found(in: s), 1)
        let data = try JSONEncoder().encode(c)
        XCTAssertEqual(try JSONDecoder().decode(EndingCollection.self, from: data), c)
    }

    func testLastFireFindsThisMorningsRing() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        // Wednesday 2026-10-28 06:30:40 JST
        let now = cal.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 6, minute: 30, second: 40))!
        let plan = AlarmPlan(hour: 6, minute: 30, weekdays: [2, 3, 4, 5, 6], enabled: true)
        let fire = plan.lastFire(before: now, calendar: cal)
        XCTAssertEqual(fire.map { now.timeIntervalSince($0) }, 40)
        // Saturday: no ring today, and yesterday's is outside the window.
        let sat = cal.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 6, minute: 31))!
        XCTAssertNil(plan.lastFire(before: sat, calendar: cal))
    }

    func testNextFireSkipsUnselectedDays() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let fri = cal.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 7, minute: 0))!
        let plan = AlarmPlan(hour: 6, minute: 30, weekdays: [2, 3, 4, 5, 6], enabled: true)
        let next = plan.nextFire(after: fri, calendar: cal)!
        XCTAssertEqual(cal.component(.weekday, from: next), 2) // Monday
    }

    func testOnlyTheFirstStoryIsFree() {
        let none = StoryAccess()
        XCTAssertTrue(none.canUse(.dark))
        XCTAssertFalse(none.canUse(.isekai))
        XCTAssertFalse(none.canUse(.hero))
        XCTAssertNil(StoryAccess.productID(for: .dark))
        XCTAssertEqual(Set(StoryAccess.allProductIDs), ["com.raitoworks.mezame.wake.story.isekai", "com.raitoworks.mezame.wake.story.hero"])
    }

    func testBuyingUnlocksOnlyThatStory() throws {
        let bought = StoryAccess(owned: [try XCTUnwrap(StoryAccess.productID(for: .hero))])
        XCTAssertTrue(bought.canUse(.hero))
        XCTAssertFalse(bought.canUse(.isekai))
        for id in StoryAccess.allProductIDs {
            XCTAssertEqual(StoryAccess.scenario(for: id).flatMap(StoryAccess.productID(for:)), id)
        }
        XCTAssertNil(StoryAccess.scenario(for: "com.raitoworks.mezame.wake.story.dark"))
        XCTAssertNil(StoryAccess.scenario(for: "com.example.other"))
    }

    func testAnAlarmAlreadySetIsNeverLostToAPurchaseCheck() {
        let none = StoryAccess()
        XCTAssertTrue(none.canSave(.isekai, replacing: .isekai))
        XCTAssertFalse(none.canSave(.isekai, replacing: .dark))
        XCTAssertTrue(none.canSave(.dark, replacing: .isekai))
    }

    func testRegisteredWakePrefersExactFireDate() {
        let fire = Date().addingTimeInterval(-12)
        let rec = RegisteredWake(id: UUID(), scenario: .isekai, isTest: true, expires: nil, plan: nil, fireDate: fire)
        XCTAssertEqual(rec.ringStart(fallback: Date()), fire)
    }
}
