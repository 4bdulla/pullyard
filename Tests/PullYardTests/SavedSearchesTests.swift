import XCTest
@testable import PullYard

@MainActor
final class SavedSearchesTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "SavedSearchesTests.\(UUID().uuidString)"
        let store = UserDefaults(suiteName: name)!
        store.removePersistentDomain(forName: name)
        return store
    }

    func testUpsertNormalizesAndPersists() throws {
        let store = defaults()
        let searches = SavedSearchStore(store: store)
        let added = try XCTUnwrap(searches.upsert(SavedSearch(name: "  ", query: "  team-review-requested:acme/sre \n  draft:false ")))
        XCTAssertEqual(added.query, "team-review-requested:acme/sre draft:false")
        XCTAssertEqual(added.name, added.query)
        XCTAssertNil(searches.upsert(SavedSearch(name: "Empty", query: "   ")))

        var edited = added
        edited.name = "SRE"
        searches.upsert(edited)
        XCTAssertEqual(searches.searches.map(\.name), ["SRE"])

        let reloaded = SavedSearchStore(store: store)
        XCTAssertEqual(reloaded.searches, searches.searches)
        reloaded.remove(added.id)
        XCTAssertTrue(SavedSearchStore(store: store).searches.isEmpty)
    }

    func testReviewQueryFallsBackToDefault() {
        let store = defaults()
        let searches = SavedSearchStore(store: store)
        XCTAssertEqual(searches.reviewQuery, "review-requested:@me")
        searches.setReviewQuery(" user-review-requested:@me ")
        XCTAssertEqual(ReviewRequestsQuery.current(store), "user-review-requested:@me")
        XCTAssertEqual(SavedSearchStore(store: store).reviewQuery, "user-review-requested:@me")
        searches.setReviewQuery("")
        XCTAssertNil(store.string(forKey: ReviewRequestsQuery.key))
        XCTAssertEqual(searches.reviewQuery, ReviewRequestsQuery.fallback)
    }

    func testSavedSearchSectionKeyRoundTrips() {
        let id = UUID()
        let section = SidebarSection.savedSearch(id)
        XCTAssertEqual(section.storageKey, "prs/saved/\(id.uuidString)")
        XCTAssertEqual(SidebarSection(storageKey: section.storageKey), section)
        XCTAssertNil(SidebarSection(storageKey: "prs/saved/not-a-uuid"))
    }
}
