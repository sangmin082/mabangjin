import SwiftUI

/// 판과 줄 합계 표시. 오른쪽에 행, 아래에 열, 오른쪽 위·아래 모서리에 두 대각선의 상태가 붙는다.
/// 퍼즐 책처럼: 굵은 테두리와 가는 괘선, 인쇄된 수는 먹, 사용자가 놓은 수는 펜.
struct BoardView: View {
    let game: GameState
    let selection: Selection?
    /// false면 합계를 숫자로 보여 주지 않고 맞음·틀림만 표시한다 (최종 시험)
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
        let fontSize = min(unit * 0.3, 17)
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Theme.sheet)
                .frame(width: grid, height: grid)
                .offset(x: 0, y: badge)

            ForEach(0..<(n * n), id: \.self) { cell in
                cellView(cell)
                    .frame(width: unit, height: unit)
                    .offset(x: CGFloat(cell % n) * unit, y: badge + CGFloat(cell / n) * unit)
            }

            gridLines(grid)
                .offset(x: 0, y: badge)
                .allowsHitTesting(false)

            // 행
            ForEach(0..<n, id: \.self) { r in
                LineBadge(status: statuses[r], showSums: showSums, fontSize: fontSize)
                    .frame(width: badge, height: unit)
                    .offset(x: grid, y: badge + CGFloat(r) * unit)
                    .accessibilityIdentifier("row-\(r)")
            }
            // 열
            ForEach(0..<n, id: \.self) { c in
                LineBadge(status: statuses[n + c], showSums: showSums, fontSize: fontSize)
                    .frame(width: unit, height: badge)
                    .offset(x: CGFloat(c) * unit, y: badge + grid)
                    .accessibilityIdentifier("col-\(c)")
            }
            // 대각선 ↘ 은 오른쪽 아래, ↙ 은 오른쪽 위. 모서리에 대각선 방향의 짧은 획을 그어 구분한다.
            LineBadge(status: statuses[2 * n], showSums: showSums, fontSize: fontSize)
                .frame(width: badge, height: badge)
                .background(DiagonalTick(descending: true))
                .offset(x: grid, y: badge + grid)
                .accessibilityIdentifier("diag-0")
            LineBadge(status: statuses[2 * n + 1], showSums: showSums, fontSize: fontSize)
                .frame(width: badge, height: badge)
                .background(DiagonalTick(descending: false))
                .offset(x: grid, y: 0)
                .accessibilityIdentifier("diag-1")
        }
        .frame(width: total.width, height: total.height, alignment: .topLeading)
    }

    /// 가는 괘선과 굵은 테두리
    private func gridLines(_ grid: CGFloat) -> some View {
        ZStack {
            Path { path in
                for i in 1..<n {
                    let p = CGFloat(i) * unit
                    path.move(to: CGPoint(x: p, y: 0))
                    path.addLine(to: CGPoint(x: p, y: grid))
                    path.move(to: CGPoint(x: 0, y: p))
                    path.addLine(to: CGPoint(x: grid, y: p))
                }
            }
            .stroke(Theme.rule, lineWidth: 1)
            Rectangle()
                .strokeBorder(Theme.ruleStrong, lineWidth: 2)
        }
        .frame(width: grid, height: grid)
    }

    private func cellView(_ cell: Int) -> some View {
        let value = game.cells[cell]
        let given = game.isGiven(cell)
        let selected = selection == .cell(cell)
        let flashed = flashedCell == cell
        return Button {
            onTap(cell)
        } label: {
            ZStack {
                // 빈 칸도 칸 크기만큼 눌리도록 바탕을 깐다
                Color.clear
                if selected {
                    Rectangle().fill(Theme.penWash)
                    Rectangle()
                        .strokeBorder(Theme.pen, lineWidth: 2)
                        .padding(1)
                } else if flashed {
                    Rectangle().fill(Theme.correct.opacity(0.14))
                }
                if value != 0 {
                    Text(verbatim: "\(value)")
                        .font(Theme.numeral(unit * 0.42, weight: given ? .semibold : .regular))
                        .foregroundStyle(given ? Theme.ink : (flashed ? Theme.correct : Theme.pen))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(width: unit, height: unit)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cell-\(cell)")
        .accessibilityLabel(Text(verbatim: "\(value)"))
    }
}

/// 대각선 합계 칸의 짧은 획
private struct DiagonalTick: View {
    let descending: Bool

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            Path { path in
                // 판 모서리에서 뻗어 나오는 방향으로 짧게
                if descending {
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: s * 0.22, y: s * 0.22))
                } else {
                    path.move(to: CGPoint(x: 0, y: s))
                    path.addLine(to: CGPoint(x: s * 0.22, y: s * 0.78))
                }
            }
            .stroke(Theme.inkFaint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
    }
}

/// 한 줄의 상태: 남은 합(숫자) 또는 맞음·틀림
struct LineBadge: View {
    let status: GameState.LineStatus
    let showSums: Bool
    let fontSize: CGFloat

    var body: some View {
        Group {
            if status.isCorrect {
                Image(systemName: "checkmark")
                    .font(.system(size: fontSize * 0.95, weight: .bold))
                    .foregroundStyle(Theme.correct)
            } else if !showSums {
                if status.isComplete {
                    Image(systemName: "xmark")
                        .font(.system(size: fontSize * 0.8, weight: .bold))
                        .foregroundStyle(Theme.seal)
                } else {
                    Circle()
                        .strokeBorder(Theme.inkFaint, lineWidth: 1.2)
                        .frame(width: fontSize * 0.5, height: fontSize * 0.5)
                }
            } else if status.isComplete {
                // 다 채웠는데 틀림: 얼마나 넘쳤는지(+) 모자란지(−)
                Text(verbatim: status.remaining < 0 ? "+\(-status.remaining)" : "−\(status.remaining)")
                    .foregroundStyle(Theme.seal)
            } else {
                Text(verbatim: "\(status.remaining)")
                    .foregroundStyle(status.remaining < 0 ? Theme.seal : Theme.inkSoft)
            }
        }
        .font(Theme.numeral(fontSize, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityLabel(Text(verbatim: label))
    }

    private var label: String {
        if status.isCorrect { return "ok" }
        return status.isComplete ? "wrong" : "\(status.remaining)"
    }
}

/// 아직 놓지 않은 타일들. 놓은 타일 자리는 점선으로 비워 둔다.
struct TrayView: View {
    let game: GameState
    let order: [Int]
    let selection: Selection?
    let columns: Int
    let tile: CGFloat
    let onTap: (Int) -> Void

    static let gap: CGFloat = 6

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
        let shape = RoundedRectangle(cornerRadius: tile * 0.2, style: .continuous)
        return Button {
            onTap(value)
        } label: {
            ZStack {
                if placed {
                    shape.strokeBorder(Theme.rule, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else {
                    shape
                        .fill(selected ? Theme.ink : Theme.sheet)
                        .shadow(color: .black.opacity(selected ? 0.18 : 0.06), radius: selected ? 4 : 0.5, y: selected ? 3 : 1)
                    shape.strokeBorder(selected ? Color.clear : Theme.rule, lineWidth: 1)
                    Text(verbatim: "\(value)")
                        .font(Theme.numeral(tile * 0.42, weight: .medium))
                        .foregroundStyle(selected ? Theme.paper : Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(width: tile, height: tile)
            .offset(y: selected ? -3 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: selected)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tile-\(value)")
        .accessibilityLabel(Text(verbatim: "\(value)"))
    }
}
