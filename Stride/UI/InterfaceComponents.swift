import SwiftUI
import UIKit

/// Measure the actual UIKit tab bar where available, with a conservative initial fallback.
struct TabBarHeightReader: UIViewRepresentable {
    @Binding var height: CGFloat
    func makeUIView(context: Context) -> Probe { Probe { if abs(height - $0) > 0.5 { height = $0 } } }
    func updateUIView(_ view: Probe, context: Context) { view.report() }
    final class Probe: UIView {
        let receive: (CGFloat) -> Void
        private var lastHeight: CGFloat = 0
        init(receive: @escaping (CGFloat) -> Void) { self.receive = receive; super.init(frame: .zero) }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
        override func didMoveToWindow() { super.didMoveToWindow(); report() }
        override func layoutSubviews() { super.layoutSubviews(); report() }
        func report() {
            guard let root = window?.rootViewController else { return }
            func find(_ controller: UIViewController) -> UITabBarController? {
                if let tabs = controller as? UITabBarController { return tabs }
                for child in controller.children { if let tabs = find(child) { return tabs } }
                return nil
            }
            guard let tabs = find(root), tabs.tabBar.bounds.height > 0 else { return }
            let measured = tabs.tabBar.bounds.height
            guard measured.isFinite, measured > 0, measured <= 150, abs(measured - lastHeight) > 0.5 else { return }
            lastHeight = measured
            DispatchQueue.main.async { [weak self] in self?.receive(measured) }
        }
    }
}

struct RunStationLine: View {
    let session: PlannedSession
    private var stations: [ActivityStation] { RunPresentation.stations(for: session.blocks) }
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(stations.indices, id: \.self) { index in
                VStack(spacing: 6) {
                    Circle().fill(OliviaTheme.ivory).frame(width: 12, height: 12).overlay(Circle().stroke(OliviaTheme.charcoal, lineWidth: 2))
                    Text(stations[index].title).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    Text("×\(stations[index].count)").font(.caption2).monospacedDigit()
                }.frame(maxWidth: .infinity)
            }
        }.background(alignment: .top) { Rectangle().fill(OliviaTheme.olive).frame(height: 3).padding(.top, 5) }
            .accessibilityElement(children: .combine)
    }
}

struct SeasonLine: View {
    let history: [RunRecord]
    let goal: TrainingGoal?
    var reported: [ReportedRun] = []
    private struct Station: Identifiable { let id: String; let title: String; let date: Date; let completed: Bool }
    private var stations: [Station] {
        var result = history.sorted { $0.startedAt < $1.startedAt }.map {
            Station(id: $0.id.uuidString, title: $0.title + ($0.finished ? "" : " · ended early"), date: $0.startedAt, completed: $0.finished)
        }
        result += reported.map {
            Station(id: $0.id.uuidString, title: $0.title + " · manually reported", date: $0.date, completed: $0.status == .completed)
        }
        // These event dates are explicitly supplied by the athlete's v2 interface specification.
        for (month, day, title) in [(1,31,"Manhattan 10K"),(2,7,"Gridiron 4M"),(2,20,"BK 5K"),(3,7,"Washington Heights 5K")] {
            if let date = Calendar.current.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12)) {
                let isGoal = goal.map { Calendar.current.isDate($0.targetDate, inSameDayAs: date) } ?? false
                result.append(Station(id: "event-\(month)-\(day)", title: title + (isGoal ? " · Goal" : ""), date: date, completed: false))
            }
        }
        if let goal, !result.contains(where: { Calendar.current.isDate($0.date, inSameDayAs: goal.targetDate) && $0.id.hasPrefix("event-") }) {
            result.append(Station(id: "goal", title: "Goal · \(goal.distanceKM.formatted()) km", date: goal.targetDate, completed: false))
        }
        return result.sorted { $0.date < $1.date }
    }
    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(stations) { station in
                    VStack(alignment: .leading, spacing: 8) {
                        Circle().fill(station.completed ? OliviaTheme.charcoal : OliviaTheme.ivory).frame(width: 14, height: 14)
                            .overlay(Circle().stroke(station.completed ? OliviaTheme.charcoal : OliviaTheme.olive, lineWidth: 2))
                        Text(station.date.formatted(.dateTime.month(.abbreviated).day())).font(.caption.bold())
                        Text(station.title).font(.caption).fixedSize(horizontal: false, vertical: true)
                    }.frame(width: 140, alignment: .leading).padding(.trailing, 12)
                }
            }.background(alignment: .top) { Rectangle().fill(OliviaTheme.olive).frame(height: 3).padding(.top, 6) }.padding(.vertical, 3)
        }.accessibilityLabel("Season route: recorded runs and planned race dates")
    }
}
