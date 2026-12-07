import Foundation

extension PlanEnvelope {
    static let schemaJSON = #"""
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Coach Oli training plan v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "schemaVersion",
    "goal",
    "sessions"
  ],
  "properties": {
    "schemaVersion": {
      "const": 1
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
    "sessions": {
      "type": "array",
      "maxItems": 500,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": [
          "id",
          "title",
          "scheduledDate",
          "environment",
          "notes",
          "blocks"
        ],
        "properties": {
          "id": {
            "type": "string",
            "format": "uuid"
          },
          "title": {
            "type": "string",
            "minLength": 1
          },
          "scheduledDate": {
            "type": "string",
            "format": "date-time",
            "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
          },
          "environment": {
            "enum": [
              "outdoor",
              "treadmill"
            ]
          },
          "notes": {
            "type": "string"
          },
          "blocks": {
            "type": "array",
            "minItems": 1,
            "maxItems": 200,
            "items": {
              "type": "object",
              "additionalProperties": false,
              "required": [
                "id",
                "title",
                "instruction"
              ],
              "properties": {
                "id": {
                  "type": "string",
                  "format": "uuid"
                },
                "title": {
                  "type": "string",
                  "minLength": 1
                },
                "instruction": {
                  "type": "string"
                },
                "durationSeconds": {
                  "type": "number",
                  "minimum": 5,
                  "maximum": 86400
                },
                "distanceMeters": {
                  "type": "number",
                  "minimum": 10,
                  "maximum": 100000
                },
                "audioID": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "format": "uuid"
                },
                "activity": {
                  "enum": [
                    "run",
                    "walk",
                    "warmup",
                    "cooldown",
                    "other",
                    null
                  ]
                },
                "phase": {
                  "enum": [
                    "warmup",
                    "main",
                    "cooldown",
                    null
                  ]
                }
              },
              "oneOf": [
                {
                  "required": [
                    "durationSeconds"
                  ],
                  "not": {
                    "required": [
                      "distanceMeters"
                    ]
                  }
                },
                {
                  "required": [
                    "distanceMeters"
                  ],
                  "not": {
                    "required": [
                      "durationSeconds"
                    ]
                  }
                }
              ]
            }
          },
          "plannedStartTime": {
            "type": [
              "string",
              "null"
            ],
            "pattern": "^([01][0-9]|2[0-3]):[0-5][0-9]$",
            "description": "Optional local wall clock HH:mm; scheduledDate remains the training date. No reminder is scheduled."
          },
          "briefingAudio": {
            "type": [
              "string",
              "null"
            ],
            "minLength": 1,
            "maxLength": 240,
            "description": "Optional filename or audio/ path matching an entry in the package audio array."
          },
          "briefingAudioID": {
            "type": [
              "string",
              "null"
            ],
            "format": "uuid",
            "description": "Resolved library reference, remapped on package import."
          }
        }
      }
    }
  },
  "description": "Merge by session id; null goal preserves existing goal. All history remains. Dates use ISO8601 without fractional seconds. Array IDs must be unique."
}
"""#
}
