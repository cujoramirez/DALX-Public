//
//  FindingsData.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import Foundation
import SwiftUI

struct FindingsJSON: Codable {
    let schemaVersion: String?
    let intendedUse: String?
    let runId: String?
    let status: String?
    let input: FindingInput?
    let boxes: [FindingBox]?
    let contours: [String: [[Double]]]?
    let report: FindingReport?
    let measurements: [Measurement]?
    let qc: QC?
    let globalScreen: GlobalScreen?

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case intendedUse = "intended_use"
        case runId = "run_id"
        case status
        case input
        case boxes
        case contours
        case report
        case measurements
        case qc
        case globalScreen = "global_screen"
    }
}
struct FindingInput: Codable {
    let filename: String?
    let sha256: String?
    let sopInstanceUid: String?

    enum CodingKeys: String, CodingKey {
        case filename
        case sha256
        case sopInstanceUid = "sop_instance_uid"
    }
}

struct FindingAudit: Codable {

    let verdict: String?
    let rationale: String?
}

struct Measurement: Codable {
    let name: String
    let value: Double?
    let unit: String?
    let status: String
    let reasonCode: String

    enum CodingKeys: String, CodingKey {
        case name, value, unit, status
        case reasonCode = "reason_code"
    }
}

struct SegAgreement: Codable {
    let lungIou: Double?
    let heartIou: Double?

    enum CodingKeys: String, CodingKey {
        case lungIou = "lung_iou"
        case heartIou = "heart_iou"
    }
}

struct QC: Codable {
    let view: String
    let scaleMode: String
    let segAgreement: SegAgreement?

    enum CodingKeys: String, CodingKey {
        case view
        case scaleMode = "scale_mode"
        case segAgreement = "seg_agreement"
    }
}

struct GlobalScreen: Codable {
    let decision: String
    let rationale: String
}

struct FindingBox: Codable, Identifiable {

    let id: String
    let xyxy: [Double]
    let score: Double
    let zone: String
    let confidence: String
    let className: String?

    let audit: FindingAudit?

    enum CodingKeys: String, CodingKey {

        case id
        case xyxy
        case score
        case zone
        case confidence
        case className = "class_name"
        case audit
    }

    init(
        id: String,
        xyxy: [Double],
        score: Double,
        zone: String = "",
        confidence: String = "",
        className: String? = nil,
        audit: FindingAudit? = nil
    ) {

        self.id = id
        self.xyxy = xyxy
        self.score = score
        self.zone = zone
        self.confidence = confidence
        self.className = className
        self.audit = audit
    }

    var layerTitle: String {

        if let className,
           !className
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .isEmpty {

            return className
        }

        switch zone {

        case "right_upper":
            return "Right Upper Zone"

        case "right_middle":
            return "Right Middle Zone"

        case "right_lower":
            return "Right Lower Zone"

        case "left_upper":
            return "Left Upper Zone"

        case "left_middle":
            return "Left Middle Zone"

        case "left_lower":
            return "Left Lower Zone"

        default:

            return zone
                .replacingOccurrences(
                    of: "_",
                    with: " "
                )
                .capitalized
        }
    }
}

struct FindingReport: Codable {
    let text: String
    let source: String?
}

// MARK: - Layer Format (ImageLayersJSON)

struct ImageLayersJSON: Codable {
    let imageId: String?
    let layers: [LayerItemJSON]?

    enum CodingKeys: String, CodingKey {
        case imageId = "image_id"
        case layers
    }
}

struct LayerItemJSON: Codable {
    let classificationId: String?
    let displayName: String?
    let themeColor: String?
    let instances: [InstanceItemJSON]?

    enum CodingKeys: String, CodingKey {
        case classificationId = "classification_id"
        case displayName = "display_name"
        case themeColor = "theme_color"
        case instances
    }
}

struct InstanceItemJSON: Codable {
    let confidence: Double?
    let boundingBox: BoundingBoxItemJSON?
    let segmentationPolygon: [PointItemJSON]?

    enum CodingKeys: String, CodingKey {
        case confidence
        case boundingBox = "bounding_box"
        case segmentationPolygon = "segmentation_polygon"
    }
}

struct BoundingBoxItemJSON: Codable {
    let x: Double
    let y: Double
    let w: Double
    let h: Double
}

struct PointItemJSON: Codable {
    let x: Double
    let y: Double
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hexStr = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hexStr).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hexStr.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 255, 51, 102)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
