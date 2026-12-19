import SwiftUI

/// 판과 줄 합계 표시. 오른쪽에 행, 아래에 열, 오른쪽 위·아래 모서리에 두 대각선의 상태가 붙는다.
struct BoardView: View {
    let game: GameState
    let selection: Selection?
    /// false면 합계를 숫자로 보여 주지 않고 맞음·틀림만 점으로 표시한다 (최종 시험)
    let showSums: Bool
    var flashedCell: Int? = nil
    /// 한 칸의 크기
    let unit: CGFloat
    let onTap: (Int) -> Void

    /// 합계 표시 띠의 두께 (칸 크기 대비)
    static let badgeRatio: CGFloat = 0.62

    static func size(n: Int, unit: CGFloat) -> CGSize {
        let badge = unit * badgeRatio
        return CGSize(width: CGFloat(n) * unit + badge, height: CGFloat(n) * unit + badge * 2)
    }

    private var n: Int { game.n }
    private var badge: CGFloat { unit * Self.badgeRatio }

    var body: some View {
        let statuses = game.lineStatuses
        let total = Self.size(n: n, unit: unit)
        let grid = CGFloat(n) * unit
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Theme.slate)
                .frame(width: grid, height: grid)
                .offset(x: 0, y: badge)

            ForEach(0..<(n * n), id: \.self) { cell in
                cellView(cell)
                    .frame(width: unit, height: unit)
                    .offset(x: CGFloat(cell % n) * unit, y: badge + CGFloat(cell / n) * unit)
            }

            // 행
            ForEach(0..<n, id: \.self) { r in
                LineBadge(status: statuses[r], showSums: showSums, fontSize: unit * 0.3)
                    .frame(width: badge, height: unit)
                    .offset(x: grid, y: badge + CGFloat(r) * unit)
                    .accessibilityIdentifier("row-\(r)")
            }
            // 열
            ForEach(0..<n, id: \.self) { c in
                LineBadge(status: statuses[n + c], showSums: showSums, fontSize: unit * 0.3)
                    .frame(width: unit, height: badge)
                    .offset(x: CGFloat(c) * unit, y: badge + grid)
                    .accessibilityIdentifier("col-\(c)")
            }
            // 대각선 ↘ 은 오른쪽 아래, ↙ 은 오른쪽 위
            LineBadge(status: statuses[2 * n], showSums: showSums, fontSize: unit * 0.3)
                .frame(width: badge, height: badge)
                .offset(x: grid, y: badge + grid)
                .accessibilityIdentifier("diag-0")
            LineBadge(status: statuses[2 * n + 1], showSums: showSums, fontSize: unit * 0.3)
                .frame(width: badge, height: badge)
                .offset(x: grid, y: 0)
                .accessibilityIdentifier("diag-1")
        }
        .frame(width: total.width, height: total.height, alignment: .topLeading)
    }

    private func cellView(_ cell: Int) -> some View {
        let value = game.cells[cell]
        let given = game.isGiven(cell)
        let selected = selection == .cell(cell)
        let fill: Color = value == 0 ? Theme.slot : (given ? Theme.stone : Theme.parchment)
        let inset = max(1.5, unit * 0.04)
        return Button {
            onTap(cell)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: unit * 0.12)
                    .fill(fill)
                if value != 0 {
                    TileFace(value: value, size: unit)
                }
                if given {
                    // 처음부터 놓인 수: 왼쪽 위의 작은 점으로 '고정'임을 표시
                    Circle()
                        .fill(Theme.ink.opacity(0.4))
                        .frame(width: max(3, unit * 0.07), height: max(3, unit * 0.07))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(unit * 0.1)
                }
                if selected {
                    RoundedRectangle(cornerRadius: unit * 0.12)
                        .strokeBorder(Theme.gold, lineWidth: 3)
                } else if flashedCell == cell {
                    RoundedRectangle(cornerRadius: unit * 0.12)
                        .strokeBorder(Theme.jade, lineWidth: 3)
                }
            }
            .padding(inset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cell-\(cell)")
        .accessibilityLabel(Text(verbatim: "\(value)"))
    }
}

/// 한 줄의 상태: 남은 합(숫자) 또는 맞음·틀림(점)
struct LineBadge: View {
    let status: GameState.LineStatus
    let showSums: Bool
    let fontSize: CGFloat

    var body: some View {
        Group {
            if status.isCorrect {
                Image(systemName: "checkmark")
                    .font(.system(size: fontSize, weight: .heavy))
                    .foregroundStyle(Theme.jade)
            } else if !showSums {
                Circle()
                    .fill(status.isComplete ? Theme.vermilion : Theme.hairline)
                    .frame(width: fontSize * 0.5, height: fontSize * 0.5)
            } else if status.isComplete {
                // 다 채웠는데 틀림: 얼마나 넘쳤는지(+) 모자란지(−)
                Text(verbatim: status.remaining < 0 ? "+\(-status.remaining)" : "−\(status.remaining)")
                    .foregroundStyle(Theme.vermilion)
            } else {
                Text(verbatim: "\(status.remaining)")
                    .foregroundStyle(status.remaining < 0 ? Theme.vermilion : Theme.textSoft)
            }
        }
        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityLabel(Text(verbatim: label))
    }

    private var label: String {
        if status.isCorrect { return "ok" }
        return status.isComplete ? "wrong" : "\(status.remaining)"
    }
}

/// 아직 놓지 않은 타일들
struct TrayView: View {
    let game: GameState
    let order: [Int]
    let selection: Selection?
    let columns: Int
    let tile: CGFloat
    let onTap: (Int) -> Void

    static let gap: CGFloat = 4

    var body: some View {
        let rows = stride(from: 0, to: order.count, by: columns).map { Array(order[$0..<min($0 + columns, order.count)]) }
        VStack(alignment: .leading, spacing: Self.gap) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: Self.gap) {
                    ForEach(rows[r], id: \.self) { value in
                        tileView(value)
                    }
                }
            }
        }
    }

    private func tileView(_ value: Int) -> some View {
        let placed = game.isPlaced(value)
        let selected = selection == .tile(value)
        return Button {
            onTap(value)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: tile * 0.14)
                    .fill(Theme.parchment)
                TileFace(value: value, size: tile)
                if selected {
                    RoundedRectangle(cornerRadius: tile * 0.14)
                        .strokeBorder(Theme.gold, lineWidth: 3)
                }
            }
            .frame(width: tile, height: tile)
            .offset(y: selected ? -3 : 0)
            .opacity(placed ? 0.12 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile-\(value)")
        .accessibilityLabel(Text(verbatim: "\(value)"))
    }
}
