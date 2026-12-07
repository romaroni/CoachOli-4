import Foundation

enum CoachFeedbackPriority: String, Codable { case high, medium, low }

struct CoachAppFeedback: Codable {
    var title: String
    var details: String
    var priority: CoachFeedbackPriority
}

struct CoachSessionAssessment: Codable {
    var runID: UUID
    var assessment: String
}

struct CoachReview: Codable, Identifiable {
    var schemaVersion: Int
    var packageType: String
    var id: UUID
    var createdAt: Date
    var coachName: String
    var goal: TrainingGoal?
    var objectives: [String]
    var performanceSummary: String
    var sessions: [CoachSessionAssessment]
    var appFeedback: [CoachAppFeedback]

    func validated() throws -> CoachReview {
        guard schemaVersion == 1, packageType == "stride.coach-review" else { throw PlanError.invalid("Expected a Coach Oli coach review, version 1.") }
        guard !coachName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, coachName.count <= 120,
              createdAt.timeIntervalSince1970.isFinite, performanceSummary.count <= 10000,
              objectives.count <= 30, sessions.count <= 500, appFeedback.count <= 100 else {
            throw PlanError.invalid("The coach review is missing a name or exceeds the report limits.")
        }
        _ = try PlanEnvelope(schemaVersion: 1, goal: goal, sessions: []).validated()
        guard objectives.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 500 }),
              Set(sessions.map(\.runID)).count == sessions.count,
              sessions.allSatisfy({ !$0.assessment.isEmpty && $0.assessment.count <= 5000 }),
              appFeedback.allSatisfy({ !$0.title.isEmpty && $0.title.count <= 200 && !$0.details.isEmpty && $0.details.count <= 5000 }) else {
            throw PlanError.invalid("Review objectives, run assessments or feedback entries are invalid.")
        }
        return self
    }
}

struct CoachReviewRequest: Codable {
    var schemaVersion = 1
    var packageType = "stride.coach-review-request"
    var generatedAt: Date
    var timezone: String
    var goal: TrainingGoal?
    var sessions: [PlannedSession]
    var runs: [RunRecord]
    var questions: [String]
    var reportedRuns: [ReportedRun] = []
    var healthWorkouts: [HealthWorkoutRecord]? = nil
    var responseSchemaJSON = CoachReview.responseSchemaJSON
    var planSchemaJSON = PlanEnvelope.schemaJSON
    var coachMessageSchemaJSON = CoachMessageManifest.schemaJSON
    var planImportBehavior = "Merge sessions by id: matching IDs update; other sessions and all history remain. Null goal preserves the current goal. Session audio references must point to existing library audio; session ZIP imports bring new audio. plannedStartTime uses local HH:mm."

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: ExportKey.self)
        try c.encode(schemaVersion, forKey: ExportKey("schemaVersion"))
        try c.encode(packageType, forKey: ExportKey("packageType"))
        try c.encode(generatedAt, forKey: ExportKey("generatedAt"))
        try c.encode(timezone, forKey: ExportKey("timezone"))
        try c.encode(goal, forKey: ExportKey("goal"))
        try c.encode(sessions, forKey: ExportKey("sessions"))
        try c.encode(runs.map { CoachingRunExport(record: $0) }, forKey: ExportKey("runs"))
        try c.encode(questions, forKey: ExportKey("questions"))
        try c.encode(reportedRuns, forKey: ExportKey("reportedRuns"))
        try c.encode(healthWorkouts ?? [], forKey: ExportKey("healthWorkouts"))
        try c.encode("healthWorkouts are read-only imports from Apple Health, labeled by source and activity. They do not restore session IDs, intervals, effort, reflections or completion against a plan. Preserve the userEntered flag: not every Health record is sensor-recorded. Separate running and walking; compare whole-workout pace only when formats are comparable. Unknown distance/HR stay null. Do not double-count native runs sharing healthWorkoutID with an imported workout id. Imported IDs are Health workout UUIDs, not planned session IDs. Use historical context in the overall review; do not fabricate per-session plan assessments. Use history for volume/frequency context without inventing missing measurements.", forKey: ExportKey("healthHistoryNotes"))
        try c.encode(responseSchemaJSON, forKey: ExportKey("responseSchemaJSON"))
        try c.encode(planSchemaJSON, forKey: ExportKey("planSchemaJSON"))
        try c.encode(coachMessageSchemaJSON, forKey: ExportKey("coachMessageSchemaJSON"))
        try c.encode(planImportBehavior, forKey: ExportKey("planImportBehavior"))
        try c.encode(2, forKey: ExportKey("runMetricsVersion"))
        try c.encode("Block distances and distance crossing times are interpolated from samples. activity is explicit when supplied; older titles are classified conservatively. Manual total corrections are allocated at update time and labeled manual_total_correction_interpolated; they are estimates, not sensor measurements. Null means unavailable, never zero. Historical metrics are not reconstructed. Health saved does not guarantee heart rate samples. Elevation gain uses accepted GPS altitude with vertical accuracy <=10m and a 3m change threshold. Audio cutoffs include transition, skip and end; replay and pause are excluded.", forKey: ExportKey("metricsNotes"))
    }

    static let reviewQuestions = [
        "Olivia, confirm the runner’s current goals and objectives, goal distance, target date, availability and success criteria. Distinguish confirmed goals from suggestions; ask for missing details.",
        "Report performance in the previous sessions using the attached runs and matching planned sessions. Compare time, distance, average pace when meaningful, completion/skips, effort and notes. Identify each assessed run by its actual runID (the id in runs). reportedRuns are separate manually reported history: preserve their source and unknown measurements; never treat them as app-recorded sensor evidence.",
        "State what the evidence supports and what is unknown. Do not invent previous runs, GPS routes, heart rate, goals or outcomes when data is absent. Treadmill distance may be manually entered or motion-estimated.",
        "Report app feedback: observed problems, usability friction and proposed improvements, with priority, reproduction steps and expected versus observed behavior where known. Label untested ideas as suggestions.",
        "Analyze source-labelled healthWorkouts for longer-term running and walking volume and frequency, and put recent coached runs in that context. Separate activities and data sources. Do not treat whole-workout pace as running-block pace or infer health, effort, plan completion or missing distances. A Health import can recover a workout without restoring its coached session.",
        "Return olivia-review.json using the stride.coach-review version-1 schema in responseSchemaJSON (a JSON string; parse it to read the schema). Preserve actual run IDs. Use goal:null if the goal is not confirmed. Individual session ZIPs and generated audio remain separate deliverables."
    ]
}

// Export the contract with every request so the coach does not need a separate kit.
extension CoachReview {
    static let responseSchemaJSON = #"""
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Stride Olivia coach review v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "schemaVersion",
    "packageType",
    "id",
    "createdAt",
    "coachName",
    "objectives",
    "performanceSummary",
    "sessions",
    "appFeedback"
  ],
  "properties": {
    "schemaVersion": {
      "const": 1
    },
    "packageType": {
      "const": "stride.coach-review"
    },
    "id": {
      "type": "string",
      "format": "uuid"
    },
    "createdAt": {
      "type": "string",
      "format": "date-time",
      "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
    },
    "coachName": {
      "type": "string",
      "maxLength": 120,
      "minLength": 1
    },
    "goal": {
      "anyOf": [
        {
          "type": "null"
        },
        {
          "type": "object",
          "additionalProperties": false,
          "required": [
            "title",
            "targetDate",
            "distanceKM"
          ],
          "properties": {
            "title": {
              "type": "string",
              "maxLength": 200,
              "minLength": 1
            },
            "targetDate": {
              "type": "string",
              "format": "date-time",
              "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
            },
            "distanceKM": {
              "type": "number",
              "exclusiveMinimum": 0,
              "maximum": 1000
            }
          }
        }
      ]
    },
    "objectives": {
      "type": "array",
      "maxItems": 30,
      "items": {
        "type": "string",
        "maxLength": 500,
        "minLength": 1
      }
    },
    "performanceSummary": {
      "type": "string",
      "maxLength": 10000
    },
    "sessions": {
      "type": "array",
      "maxItems": 500,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": [
          "runID",
          "assessment"
        ],
        "properties": {
          "runID": {
            "type": "string",
            "format": "uuid"
          },
          "assessment": {
            "type": "string",
            "maxLength": 5000,
            "minLength": 1
          }
        }
      }
    },
    "appFeedback": {
      "type": "array",
      "maxItems": 100,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": [
          "title",
          "details",
          "priority"
        ],
        "properties": {
          "title": {
            "type": "string",
            "maxLength": 200,
            "minLength": 1
          },
          "details": {
            "type": "string",
            "maxLength": 5000,
            "minLength": 1
          },
          "priority": {
            "enum": [
              "high",
              "medium",
              "low"
            ]
          }
        }
      }
    }
  }
}
"""#
}
