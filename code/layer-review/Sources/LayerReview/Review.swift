// An independent model of a visibility round trip on synthetic identifiers.
// There is no renderer, tracking input or patient data in this package.
public struct Review {
    public enum Role { case face, upper, lower, bone, other }
    public enum Choice { case inside, first, second, restore }
    public struct Layer {
        public let id: String
        public let role: Role
        public let group: String?
        public init(_ id: String, _ role: Role, confirmedGroup: String?) {
            self.id = id
            self.role = role
            self.group = confirmedGroup
        }
    }

    private let revision: Int
    private let members: [Layer]
    private let baseline: Set<String>

    /// A missing group means that alignment has not been confirmed.
    public init?(revision: Int, members: [Layer], visible: Set<String>) {
        let ids = Set(members.map(\.id))
        guard members.count >= 2, ids.count == members.count,
              !ids.contains(""), visible.isSubset(of: ids),
              let group = members.first?.group, !group.isEmpty,
              members.allSatisfy({ $0.group == group }),
              members.contains(where: { $0.role != .other && visible.contains($0.id) })
        else { return nil }
        self.revision = revision
        self.members = members
        self.baseline = visible
    }

    /// The caller increments the revision for any change of membership,
    /// identity, role or alignment. Visibility alone does not change it.
    public func visible(_ choice: Choice, at currentRevision: Int,
                        selected: Set<String> = []) -> Set<String>? {
        guard currentRevision == revision else { return nil }
        let known = members.filter { $0.role != .other }
        let untouched = baseline.subtracting(known.map(\.id))
        switch choice {
        case .restore:
            return baseline
        case .inside:
            let faces = Set(known.filter { $0.role == .face }.map(\.id))
            let remaining = baseline.subtracting(faces)
            guard !baseline.isDisjoint(with: faces), remaining != untouched else { return nil }
            return remaining
        case .first, .second:
            let pair = known.filter { selected.contains($0.id) }
            guard selected.count == 2, pair.count == 2,
                  pair[0].role == pair[1].role else { return nil }
            // Stable input order carries no chronological meaning.
            return untouched.union([pair[choice == .first ? 0 : 1].id])
        }
    }
}
