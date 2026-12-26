//
//  FindingsParserService.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//
import Foundation
import SwiftUI

struct ParsedFindings {
    let annotations: [Annotation]
    let reportLines: [String]
    let contours: [String: [[Double]]]
    let measurements: [Measurement]
    let qc: QC?
    let globalScreen: GlobalScreen?
}

final class FindingsParserService {

    enum ParserError: Error {
            case invalidFormat
        }

    func parseJSON(
        data: Data,
        imageSize: CGSize? = nil
    ) throws -> ParsedFindings {

        let decoder = JSONDecoder()

        // MARK: - FindingsJSON
        //
        // /analyze returns the full DALX findings contract.
        // Check this format first so we preserve:
        // boxes -> audit -> rationale.
        if let findings =
            try? decoder.decode(
                FindingsJSON.self,
                from: data
            ),
           (findings.measurements != nil || findings.qc != nil) {

            let annotations =
                convertToAnnotations(
                    findings: findings,
                    imageSize: imageSize
                )

            var reportLines =
                findings.report?.text
                    .components(
                        separatedBy: "\n"
                    )
                    .filter {
                        !$0
                            .trimmingCharacters(
                                in: .whitespacesAndNewlines
                            )
                            .isEmpty
                    } ?? []

            if reportLines.isEmpty {
                reportLines = [
                    "No report information available."
                ]
            }

            return ParsedFindings(
                annotations: annotations,
                reportLines: reportLines,
                contours: findings.contours ?? [:],
                measurements: findings.measurements ?? [],
                qc: findings.qc,
                globalScreen: findings.globalScreen
            )
        }

        // MARK: - ImageLayersJSON
        //
        // Keep the existing format as a fallback for older
        // JSON files that only contain image layers.
        if let imageLayers =
            try? decoder.decode(
                ImageLayersJSON.self,
                from: data
            ),
           let layers = imageLayers.layers,
           !layers.isEmpty {

            let annotations =
                convertToAnnotations(
                    imageLayers: imageLayers,
                    imageSize: imageSize
                )

            let reportLines =
                layers.map { layer in

                    let count =
                        layer.instances?.count ?? 0

                    return
                        "\(layer.displayName ?? "Finding"): \(count) region(s) detected."
                }

            return ParsedFindings(
                annotations: annotations,
                reportLines: reportLines,
                contours: [:],
                measurements: [],
                qc: nil,
                globalScreen: nil
            )
        }

        throw ParserError.invalidFormat
    }

    func convertToAnnotations(
        imageLayers: ImageLayersJSON,
        imageSize: CGSize? = nil
    ) -> [Annotation] {

        guard let layers =
            imageLayers.layers
        else {
            return []
        }

        var result: [Annotation] = []

        for layer in layers {

            let layerName =
                layer.displayName
                ?? layer.classificationId
                ?? "Annotation"

            let color =
                colorForLayerName(
                    layerName,
                    fallbackHex: layer.themeColor
                )

            guard let instances =
                layer.instances
            else {
                continue
            }

            for instance in instances {

                guard let bbox =
                    instance.boundingBox
                else {
                    continue
                }

                let isPixelBased =
                    bbox.x > 1.0 ||
                    bbox.y > 1.0 ||
                    bbox.w > 1.0 ||
                    bbox.h > 1.0

                let scaleW =
                    isPixelBased
                    ? max(
                        imageSize?.width ?? 1.0,
                        1.0
                    )
                    : 1.0

                let scaleH =
                    isPixelBased
                    ? max(
                        imageSize?.height ?? 1.0,
                        1.0
                    )
                    : 1.0

                let normX =
                    max(
                        0,
                        min(
                            1.0,
                            bbox.x / scaleW
                        )
                    )

                let normY =
                    max(
                        0,
                        min(
                            1.0,
                            bbox.y / scaleH
                        )
                    )

                let normW =
                    max(
                        0,
                        min(
                            1.0,
                            bbox.w / scaleW
                        )
                    )

                let normH =
                    max(
                        0,
                        min(
                            1.0,
                            bbox.h / scaleH
                        )
                    )

                let rect =
                    CGRect(
                        x: normX,
                        y: normY,
                        width: normW,
                        height: normH
                    )

                let conf =
                    instance.confidence ?? 1.0

                result.append(
                    Annotation(
                        title: layerName,
                        score: "\(Int(conf * 100))%",
                        rect: rect,
                        color: color,
                        layerName: layerName
                    )
                )
            }
        }

        return result
    }

    func convertToAnnotations(
        findings: FindingsJSON,
        imageSize: CGSize? = nil
    ) -> [Annotation] {

        guard let boxes =
            findings.boxes
        else {
            return []
        }

        return boxes.map { box in

            let rect: CGRect

            if box.xyxy.count >= 4 {

                let x1 =
                    CGFloat(box.xyxy[0])

                let y1 =
                    CGFloat(box.xyxy[1])

                let x2 =
                    CGFloat(box.xyxy[2])

                let y2 =
                    CGFloat(box.xyxy[3])

                let isPixelBased =
                    x2 > 1.0 ||
                    y2 > 1.0

                let w =
                    isPixelBased
                    ? max(
                        imageSize?.width ?? 1.0,
                        1.0
                    )
                    : 1.0

                let h =
                    isPixelBased
                    ? max(
                        imageSize?.height ?? 1.0,
                        1.0
                    )
                    : 1.0

                let normX =
                    max(
                        0,
                        min(
                            1.0,
                            x1 / w
                        )
                    )

                let normY =
                    max(
                        0,
                        min(
                            1.0,
                            y1 / h
                        )
                    )

                let normWidth =
                    max(
                        0,
                        min(
                            1.0,
                            (x2 - x1) / w
                        )
                    )

                let normHeight =
                    max(
                        0,
                        min(
                            1.0,
                            (y2 - y1) / h
                        )
                    )

                rect =
                    CGRect(
                        x: normX,
                        y: normY,
                        width: normWidth,
                        height: normHeight
                    )

            } else {

                rect = .zero
            }

            let scorePercent =
                Int(box.score * 100)

            let verdict = box.audit?.verdict
            let isExploratory = box.confidence == "exploratory"

            // unconfirmed box's headline withholds the class name (the schema's
            // own class_name description: "render it subordinate to the box,
            // never as a headline" -- true always, but load-bearing once the
            // audit has actively disagreed). The class survives as
            // `detectedClass` for the detail sidebar.
            let headline = verdict == "unconfirmed" ? "Abnormality detected" : box.layerTitle

            let color =
                colorForLayerName(
                    box.layerTitle,
                    fallbackHex: nil
                )

            return Annotation(
                title: headline,
                score: "\(scorePercent)%",
                rect: rect,
                color: color,
                layerName: box.layerTitle,
                rationale: box.audit?.rationale,
                verdict: verdict,
                isExploratory: isExploratory,
                detectedClass: box.className
            )
        }
    }

    private func colorForLayerName(
        _ name: String,
        fallbackHex: String? = nil
    ) -> Color {

        if let hex = fallbackHex,
           !hex.isEmpty {

            return Color(hex: hex)
        }

        let lower =
            name.lowercased()

        if lower.contains("aortic") {
            return Color(hex: "#E53935")
        }

        if lower.contains("atelectasis") {
            return Color(hex: "#FB8C00")
        }

        if lower.contains("calcification") {
            return Color(hex: "#FDD835")
        }

        if lower.contains("cardiomegaly") {
            return Color(hex: "#FF3366")
        }

        if lower.contains("consolidation") {
            return Color(hex: "#43A047")
        }

        if lower.contains("ild") {
            return Color(hex: "#00ACC1")
        }

        if lower.contains("infiltration") {
            return Color(hex: "#1E88E5")
        }

        if lower.contains("opacity") {
            return Color(hex: "#3F51B5")
        }

        if lower.contains("nodule") ||
            lower.contains("mass") {

            return Color(hex: "#8E24AA")
        }

        if lower.contains("other") ||
            lower.contains("lesion") {

            return Color(hex: "#D81B60")
        }

        if lower.contains("effusion") {
            return Color(hex: "#00BCD4")
        }

        if lower.contains("thickening") {
            return Color(hex: "#009688")
        }

        if lower.contains("pneumothorax") {
            return Color(hex: "#FF9800")
        }

        if lower.contains("fibrosis") {
            return Color(hex: "#9C27B0")
        }

        return .dalxAccent
    }
}
