import SwiftUI
import UIKit

public struct SheetRow: Identifiable, Equatable {
    public let id: String
    public let list: String
    public let values: [String]
    /// Optional sort value for each data column, matching `values` by position.
    /// When any row gives a value for a column, that column sorts by these numbers
    /// instead of its text (for ranked words like No / Some / Yes / Very). Rows with nil go to the bottom.
    public let sortValues: [Double?]

    public init(id: String, list: String, values: [String], sortValues: [Double?] = []) {
        self.id = id
        self.list = list
        self.values = Array(values.prefix(4))
        self.sortValues = Array(sortValues.prefix(4))
    }
}

public struct SheetView<Top: View, Bottom: View>: View {
    let rows: [SheetRow]
    var title0: String = ""
    var titles: [String] = []
    var subtitles: [String] = []
    let topContent: Top
    let bottomContent: Bottom
    var accent: Color = Color(red: 0, green: 82/255, blue: 136/255)

    private let border = Color(red: 216/255, green: 218/255, blue: 221/255)
    private let stripe = Color(red: 244/255, green: 245/255, blue: 246/255)
    @State private var hOffset: CGFloat = 0
    @State private var sortColumn: Int? = nil
    @State private var sortAscending = false
    private let topID = "sheet.top"

    public init(rows: [SheetRow], title0: String = "", titles: [String] = [], subtitles: [String] = [],
                accent: Color = Color(red: 0, green: 82/255, blue: 136/255),
                @ViewBuilder topContent: () -> Top, @ViewBuilder bottomContent: () -> Bottom) {
        self.rows = rows
        self.title0 = title0
        self.titles = Array(titles.prefix(5))
        self.subtitles = Array(subtitles.prefix(5))
        self.topContent = topContent()
        self.bottomContent = bottomContent()
        self.accent = accent
    }

    public var body: some View {
        RibbonShell(title0: title0, top: topContent, bottom: bottomContent) { band, textScale, size in
            sheet(width: size.width, textScale: textScale)
                .frame(height: band)
                .clipped()
        }
    }

    private var columnCount: Int { min(5, max(titles.count, rows.map { $0.values.count + 1 }.max() ?? 1)) }
    private var showSubtitles: Bool { subtitles.contains { !$0.isEmpty } }

    private func columnWidth(_ index: Int, screen: CGFloat) -> CGFloat {
        let header = titles.indices.contains(index) ? titles[index] : ""
        let sub = subtitles.indices.contains(index) ? subtitles[index] : ""
        let cells = index == 0
            ? rows.map { $0.list }
            : rows.map { $0.values.indices.contains(index - 1) ? $0.values[index - 1] : "" }
        let longest = ([header, sub] + cells).map { CGFloat($0.count) }.max() ?? 1
        let natural = max(72, longest * 9 + 20 + caretRoom)
        let cap = index == 0 ? screen * 0.40 : screen * 0.60
        return min(natural, cap)
    }

    /// Extra width per column so the sort caret never covers the title.
    private let caretRoom: CGFloat = 12

    private func cellText(_ row: SheetRow, _ index: Int) -> String {
        index == 0 ? row.list : (row.values.indices.contains(index - 1) ? row.values[index - 1] : "")
    }

    /// Caller-supplied sort values for a data column, or nil when no row gives one.
    private func sortValues(_ index: Int) -> [Double?]? {
        guard index > 0 else { return nil }
        let v = rows.map { $0.sortValues.indices.contains(index - 1) ? $0.sortValues[index - 1] : nil }
        return v.contains { $0 != nil } ? v : nil
    }

    /// Rows in display order. Unsorted until a header is tapped.
    private var displayRows: [SheetRow] {
        guard let col = sortColumn, col < columnCount else { return rows }
        let order = sortValues(col).map { SheetSort.order(numbers: $0, ascending: sortAscending) }
            ?? SheetSort.order(rows.map { cellText($0, col) }, ascending: sortAscending)
        return order.map { rows[$0] }
    }

    /// First tap: number columns (and columns with sort values) descending, text columns A–Z. Same column again: flip.
    private func tapHeader(_ index: Int) {
        if sortColumn == index {
            sortAscending.toggle()
        } else {
            sortColumn = index
            sortAscending = sortValues(index) == nil && SheetSort.isTextColumn(rows.map { cellText($0, index) })
        }
    }

    private func widths(for screen: CGFloat) -> [CGFloat] {
        (0..<columnCount).map { columnWidth($0, screen: screen) }
    }

    private func sheet(width: CGFloat, textScale: CGFloat) -> some View {
        let w = widths(for: width)
        let shown = displayRows
        return ScrollViewReader { proxy in
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    Color.clear.frame(width: w[0], height: 1)
                        .overlay(alignment: .topLeading) { header(0, width: w[0]) }
                        .frame(width: w[0])
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(1..<columnCount, id: \.self) { i in
                            header(i, width: w[i]).frame(width: w[i])
                        }
                    }
                    .offset(x: -hOffset)
                    .frame(width: max(width - w[0], 0), alignment: .leading)
                    .clipped()
                    .contentShape(Rectangle()) // headers scrolled out of view must not catch taps
                }
                ScrollView(.vertical, showsIndicators: true) {
                    HStack(alignment: .top, spacing: 0) {
                        dataColumn(0, rows: shown, width: w[0]).frame(minWidth: w[0], maxWidth: w[0])
                        ScrollView(.horizontal, showsIndicators: true) {
                            HStack(alignment: .top, spacing: 0) {
                                ForEach(1..<columnCount, id: \.self) { i in
                                    dataColumn(i, rows: shown, width: w[i]).frame(width: w[i])
                                }
                            }
                            .background(SheetOffsetProbe { hOffset = $0 })
                        }
                    }
                    .id(topID)
                }
            }
            .onChange(of: sortColumn) { _, _ in proxy.scrollTo(topID, anchor: .top) }
            .onChange(of: sortAscending) { _, _ in proxy.scrollTo(topID, anchor: .top) }
        }
        .id(columnCount)
        .onAppear { hOffset = 0 }
        .frame(maxWidth: width)
    }

    private func dataColumn(_ index: Int, rows: [SheetRow], width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                cell(cellText(row, index), width: width, weight: .regular, fill: .white)
            }
        }
    }

    private func header(_ index: Int, width: CGFloat) -> some View {
        let title = titles.indices.contains(index) ? titles[index] : ""
        let active = sortColumn == index
        return Button { tapHeader(index) } label: {
            VStack(spacing: 0) {
                cell(title, width: width, weight: .semibold, fill: stripe, inset: caretRoom)
                    .overlay(alignment: .trailing) {
                        if active {
                            Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(accent)
                                .padding(.trailing, 4)
                        }
                    }
                if showSubtitles {
                    cell(subtitles.indices.contains(index) ? subtitles[index] : "", width: width, weight: .regular, fill: stripe)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(active ? (sortAscending ? "Sorted ascending" : "Sorted descending") : "")
        .accessibilityHint("Sorts the sheet by this column")
    }

    /// `inset` keeps text clear of both edges so a centered title never sits under the caret.
    private func cell(_ text: String, width: CGFloat, weight: Font.Weight, fill: Color, inset: CGFloat = 0) -> some View {
        Text(text)
            .font(.system(size: 15, weight: weight))
            .foregroundStyle(Color.black)
            .lineLimit(3)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.center)
            .padding(.horizontal, inset)
            .frame(width: width, height: 52)
            .background(fill)
            .overlay(Rectangle().stroke(border, lineWidth: 0.5))
    }
}






private struct SheetOffsetProbe: UIViewRepresentable {
    var onChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            guard let scroll = uiView.enclosingScrollView, context.coordinator.token == nil else { return }
            context.coordinator.token = scroll.observe(\.contentOffset, options: [.new]) { view, _ in
                DispatchQueue.main.async { self.onChange(view.contentOffset.x) }
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator { var token: NSKeyValueObservation? }
}

private extension UIView {
    var enclosingScrollView: UIScrollView? {
        sequence(first: superview, next: { $0?.superview }).compactMap { $0 as? UIScrollView }.first
    }
}
