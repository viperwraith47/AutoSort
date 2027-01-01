import Foundation

/// Pure, synchronous rule evaluation.
///
/// Priority, in order:
/// 1. Source-specific rules outrank Any App rules.
/// 2. More specified predicates outrank fewer (source, file type, filename).
/// 3. Earlier list position breaks ties.
///
/// List order can never promote a generic rule above a source-specific one; the
/// UI states this explicitly so reordering is never presented as an override.
public struct RuleMatcher: Sendable {
    public init() {}

    public struct Match: Equatable, Sendable {
        public let rule: Rule
        public let index: Int
        public init(rule: Rule, index: Int) {
            self.rule = rule
            self.index = index
        }
    }

    public func bestMatch(for snapshot: FileSnapshot, rules: [Rule]) -> Match? {
        var best: Match?
        for (index, rule) in rules.enumerated() where rule.matches(snapshot) {
            let candidate = Match(rule: rule, index: index)
            guard let current = best else {
                best = candidate
                continue
            }
            if Self.outranks(candidate, current) {
                best = candidate
            }
        }
        return best
    }

    public func decide(for snapshot: FileSnapshot, rules: [Rule]) -> RoutingDecision {
        if rules.isEmpty { return .leaveInPlace(.noRulesConfigured) }
        if let match = bestMatch(for: snapshot, rules: rules) {
            return .move(
                ruleID: match.rule.id,
                ruleSummary: match.rule.summary,
                destination: match.rule.destination
            )
        }
        if snapshot.source.isUnknown {
            let hasSourceSpecific = rules.contains { $0.isEnabled && $0.source.isSpecific }
            if hasSourceSpecific { return .leaveInPlace(.sourceUnknownAndOnlySourceSpecificRules) }
        }
        return .leaveInPlace(.noMatchingRule)
    }

    public static func outranks(_ lhs: Match, _ rhs: Match) -> Bool {
        if lhs.rule.source.isSpecific != rhs.rule.source.isSpecific {
            return lhs.rule.source.isSpecific
        }
        if lhs.rule.specificity != rhs.rule.specificity {
            return lhs.rule.specificity > rhs.rule.specificity
        }
        return lhs.index < rhs.index
    }

    /// Deterministic ordering used by the rules list so the visible order matches
    /// the evaluation order.
    public func priorityOrdered(_ rules: [Rule]) -> [Match] {
        rules.enumerated()
            .map { Match(rule: $0.element, index: $0.offset) }
            .sorted { Self.outranks($0, $1) }
    }
}
