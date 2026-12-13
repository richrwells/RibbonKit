import Foundation

/// Sort rules for `SheetView` columns.
///
/// - A cell's value is the number at its start: whole, decimal, fraction ("3/8"),
///   or mixed ("1 1/4", "1-1/4"). A leading "#" and thousands commas are ignored.
///   "1/4-20" reads as 0.25, "#10-24" as 10, "12,800" as 12800.
/// - A column is a number column when at least half of its non-blank cells start with a number.
///   Otherwise it is a text column, compared A–Z with natural number order ("Grade 5" before "Grade 10").
/// - Number columns sort descending on the first tap. Text columns sort A–Z on the first tap.
///   Each further tap on the same column flips the direction.
/// - Blank cells ("", "—", "–", "-") always go to the bottom, in either direction.
/// - In a number column, cells with no leading number go after the numbers and before the blanks.
/// - Equal cells keep their original row order.
/// - A caller can supply its own sort numbers for a column (`SheetRow.sortValues`).
///   That column then sorts as a number column on those values; rows without one go to the bottom.
enum SheetSort {
    enum Key: Equatable {
        case number(Double)
        case text(String)
        case blank
    }

    static func isBlank(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty || s == "—" || s == "–" || s == "-"
    }

    private static let leading = try! NSRegularExpression(
        pattern: #"^\s*#?\s*(-)?(?:(\d+)[ -](\d+)/(\d+)|(\d+)/(\d+)|(\d[\d,]*(?:\.\d*)?|\.\d+))"#
    )

    /// The number at the start of the cell, or nil if it does not start with one.
    static func leadingNumber(_ raw: String) -> Double? {
        let ns = raw as NSString
        guard let m = leading.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func group(_ i: Int) -> String? {
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
        let sign: Double = group(1) == nil ? 1 : -1
        if let w = group(2), let n = group(3), let d = group(4),
           let wv = Double(w), let nv = Double(n), let dv = Double(d), dv != 0 {
            return sign * (wv + nv / dv)
        }
        if let n = group(5), let d = group(6), let nv = Double(n), let dv = Double(d), dv != 0 {
            return sign * (nv / dv)
        }
        if let v = group(7), let dv = Double(v.replacingOccurrences(of: ",", with: "")) {
            return sign * dv
        }
        return nil
    }

    static func isTextColumn(_ cells: [String]) -> Bool {
        let filled = cells.filter { !isBlank($0) }
        guard !filled.isEmpty else { return true }
        let numeric = filled.filter { leadingNumber($0) != nil }.count
        return numeric * 2 < filled.count
    }

    static func key(_ raw: String, textColumn: Bool) -> Key {
        if isBlank(raw) { return .blank }
        if !textColumn, let n = leadingNumber(raw) { return .number(n) }
        return .text(raw.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static func rank(_ k: Key) -> Int {
        switch k {
        case .number: return 0
        case .text: return 1
        case .blank: return 2
        }
    }

    /// Row indices in display order for caller-supplied sort numbers. Nil goes to the bottom.
    static func order(numbers: [Double?], ascending: Bool) -> [Int] {
        numbers.indices.sorted { a, b in
            switch (numbers[a], numbers[b]) {
            case let (x?, y?) where x != y: return ascending ? x < y : x > y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a < b
            }
        }
    }

    /// Row indices in display order for one column's cells.
    static func order(_ cells: [String], ascending: Bool) -> [Int] {
        let text = isTextColumn(cells)
        let keys = cells.map { key($0, textColumn: text) }
        return cells.indices.sorted { a, b in
            let ka = keys[a], kb = keys[b]
            if rank(ka) != rank(kb) { return rank(ka) < rank(kb) }
            switch (ka, kb) {
            case let (.number(x), .number(y)) where x != y:
                return ascending ? x < y : x > y
            case let (.text(x), .text(y)):
                let c = x.localizedStandardCompare(y)
                if c != .orderedSame { return ascending ? c == .orderedAscending : c == .orderedDescending }
            default:
                break
            }
            return a < b
        }
    }
}
