import Foundation

extension CoachMessageManifest {
    static let schemaJSON = #"""
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Coach Oli coach-message ZIP v1",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "schemaVersion",
    "packageType",
    "packageID",
    "message",
    "audio"
  ],
  "properties": {
    "schemaVersion": {
      "const": 1
    },
    "packageType": {
      "const": "stride.coach-message"
    },
    "packageID": {
      "type": "string",
      "format": "uuid"
    },
    "message": {
      "type": "object",
      "additionalProperties": false,
      "required": [
        "id",
        "createdAt",
        "title",
        "text",
        "kind",
        "moment"
      ],
      "properties": {
        "id": {
          "type": "string",
          "format": "uuid"
        },
        "createdAt": {
          "type": "string",
          "format": "date-time",
          "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
        },
        "title": {
          "type": "string",
          "minLength": 1,
          "maxLength": 200
        },
        "text": {
          "type": "string",
          "minLength": 1,
          "maxLength": 10000
        },
        "kind": {
          "enum": [
            "restDay",
            "recap",
            "milestone"
          ]
        },
        "moment": {
          "enum": [
            "departure",
            "nextStation",
            "recovery",
            "climb"
          ]
        },
        "runID": {
          "anyOf": [
            {
              "type": "string",
              "format": "uuid"
            },
            {
              "type": "null"
            }
          ]
        },
        "audioID": {
          "anyOf": [
            {
              "type": "string",
              "format": "uuid"
            },
            {
              "type": "null"
            }
          ]
        },
        "validFrom": {
          "anyOf": [
            {
              "type": "string",
              "format": "date-time",
              "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
            },
            {
              "type": "null"
            }
          ]
        },
        "expiresAt": {
          "anyOf": [
            {
              "type": "string",
              "format": "date-time",
              "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$"
            },
            {
              "type": "null"
            }
          ]
        }
      },
      "allOf": [
        {
          "if": {
            "properties": {
              "kind": {
                "const": "recap"
              }
            }
          },
          "then": {
            "required": [
              "runID"
            ],
            "properties": {
              "runID": {
                "type": "string",
                "format": "uuid"
              }
            }
          }
        }
      ]
    },
    "audio": {
      "type": "array",
      "maxItems": 1,
      "items": {
        "type": "object",
        "additionalProperties": false,
        "required": [
          "id",
          "name",
          "path"
        ],
        "properties": {
          "id": {
            "type": "string",
            "format": "uuid"
          },
          "name": {
            "type": "string",
            "minLength": 1,
            "maxLength": 200
          },
          "path": {
            "type": "string",
            "pattern": "^audio/[A-Za-z0-9._/-]+\\.(mp3|m4a|wav|caf|aiff|aif)$"
          }
        }
      }
    }
  }
}
"""#
}
