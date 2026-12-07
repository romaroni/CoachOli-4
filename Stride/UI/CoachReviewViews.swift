import SwiftUI

func readCoachReview(_ url: URL) throws -> CoachReview {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 2_000_000 else {
        throw PlanError.invalid("Choose a coach report smaller than 2 MB.")
    }
    let data = try Data(contentsOf: url)
    do {
        return try JSONCodec.decoder.decode(CoachReview.self, from: data).validated()
    } catch DecodingError.keyNotFound(let key, let context) {
        let path = (context.codingPath.map { $0.stringValue } + [key.stringValue]).joined(separator: ".")
        throw PlanError.invalid("Olivia’s review is missing the required field ‘\(path)’. Share a new request from Today → Settings → From Olivia: it includes the exact review schema. Ask Olivia to return a coach review JSON, then use Import Olivia’s review.")
    } catch is DecodingError {
        throw PlanError.invalid("Olivia’s review has a field with the wrong format. Share a new request from Today → Settings → From Olivia, which includes the exact review schema, and ask Olivia to regenerate the review JSON.")
    }
}

struct CoachReviewDraft: Identifiable { let id = UUID(); let review: CoachReview }

struct CoachReviewContent: View {
    @EnvironmentObject private var store: AppStore
    let review: CoachReview
    var body: some View {
        Section("Olivia’s review") {
            Text(review.coachName).font(.headline)
            Text(review.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(OliviaTheme.charcoal)
        }
        if let goal = review.goal {
            Section("Goal") {
                Text(goal.title).font(.headline)
                Text("\(goal.distanceKM.formatted()) km · \(goal.targetDate.formatted(date: .abbreviated, time: .omitted))")
            }
        }
        if !review.objectives.isEmpty {
            Section("Objectives") { ForEach(Array(review.objectives.enumerated()), id: \.offset) { _, objective in Text(objective) } }
        }
        Section("Previous-session performance") {
            Text(review.performanceSummary.isEmpty ? "No performance summary supplied." : review.performanceSummary)
            ForEach(review.sessions, id: \.runID) { assessment in
                if let record = store.data.history.first(where: { $0.id == assessment.runID }) {
                    NavigationLink { RunHistoryDetail(record: record) } label: {
                        VStack(alignment: .leading, spacing: 5) { Text(record.title).font(.headline); Text(assessment.assessment).font(.subheadline) }
                    }
                } else if let report = (store.data.reportedHistory ?? []).first(where: { $0.id == assessment.runID }) {
                    NavigationLink { ReportedRunDetail(record: report) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(report.title).font(.headline)
                            Text("Manually reported").font(.caption.bold())
                            Text(assessment.assessment)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(assessment.assessment)
                        Text("This assessed run ID is not in this phone’s saved history.").font(.caption).foregroundStyle(OliviaTheme.danger)
                    }
                }
            }
        }
        Section("App feedback") {
            if review.appFeedback.isEmpty { Text("No app feedback supplied.").foregroundStyle(OliviaTheme.charcoal) }
            ForEach(Array(review.appFeedback.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(item.priority.rawValue.uppercased()) · \(item.title)").font(.headline)
                    Text(item.details).font(.subheadline)
                }
            }
        }
    }
}

struct CoachReviewPreview: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let review: CoachReview
    @State private var applyGoal = true
    var body: some View {
        NavigationStack {
            List {
                StoreErrorNotice()
                Text("Review Olivia’s response before saving it. Your run history and sessions are not overwritten.").font(.footnote)
                CoachReviewContent(review: review)
                Section {
                    if review.goal != nil { Toggle("Use Olivia’s goal in Coach Oli", isOn: $applyGoal) }
                    Button("Import review") { if store.importCoachReview(review, applyGoal: applyGoal) { dismiss() } }.buttonStyle(RunButtonStyle())
                }
            }.oliviaSurface().navigationTitle("Review preview").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct SavedCoachReviewView: View {
    @EnvironmentObject private var store: AppStore
    let review: CoachReview
    @State private var exportURL: URL?
    var body: some View {
        List {
            CoachReviewContent(review: review)
            Section {
                Button("Prepare review to share") { exportURL = store.exportCoachReview() }
                if let exportURL { ShareLink("Share Olivia’s review", item: exportURL) }
            }
        }.oliviaSurface().navigationTitle("Olivia’s review")
    }
}
