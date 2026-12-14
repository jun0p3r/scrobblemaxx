/// A user whose listening resembles yours. `similarity` runs from 0 to 1.
public struct SimilarUser: Decodable, Hashable, Identifiable, Sendable {
    public var userName: String
    public var similarity: Double

    public var id: String { userName }
}
