import Foundation

struct SavedSearch: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var query: String

    static func normalize(_ query: String) -> String {
        query.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

enum ReviewRequestsQuery {
    static let key = "prs.reviewRequestsQuery"
    static let fallback = "review-requested:@me"

    static func current(_ defaults: UserDefaults = .standard) -> String {
        let query = SavedSearch.normalize(defaults.string(forKey: key) ?? "")
        return query.isEmpty ? fallback : query
    }
}

@Observable
@MainActor
final class SavedSearchStore {
    static let shared = SavedSearchStore()

    private let store: UserDefaults
    private let key = "prs.savedSearches"
    private(set) var searches: [SavedSearch] = []
    private(set) var reviewQuery: String

    init(store: UserDefaults = .standard) {
        self.store = store
        reviewQuery = ReviewRequestsQuery.current(store)
        if let data = store.data(forKey: key), let saved = try? JSONDecoder().decode([SavedSearch].self, from: data) {
            searches = saved
        }
    }

    func search(_ id: UUID) -> SavedSearch? {
        searches.first { $0.id == id }
    }

    @discardableResult
    func upsert(_ search: SavedSearch) -> SavedSearch? {
        let query = SavedSearch.normalize(search.query)
        guard !query.isEmpty else { return nil }
        let name = search.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = SavedSearch(id: search.id, name: name.isEmpty ? query : name, query: query)
        if let i = searches.firstIndex(where: { $0.id == saved.id }) {
            searches[i] = saved
        } else {
            searches.append(saved)
        }
        save()
        return saved
    }

    func remove(_ id: UUID) {
        searches.removeAll { $0.id == id }
        save()
    }

    func setReviewQuery(_ raw: String) {
        let query = SavedSearch.normalize(raw)
        if query.isEmpty || query == ReviewRequestsQuery.fallback {
            store.removeObject(forKey: ReviewRequestsQuery.key)
        } else {
            store.set(query, forKey: ReviewRequestsQuery.key)
        }
        reviewQuery = ReviewRequestsQuery.current(store)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(searches) { store.set(data, forKey: key) }
    }
}
