//
//  AnnotatedImageRenderer.swift
//  DALX
//
//  Created by Carolyn Santana on 18/08/26.
//

import AppKit
import SwiftUI

enum AnnotatedImageRenderer {

    static func render(
        image: NSImage,
        annotations: [Annotation],
        segmentationContours: [String: [[Double]]] = [:],
        segmentationOpacity: CGFloat = 0.05,
        showLabels: Bool = true
    ) -> NSImage {

        let size = image.size
        let zoom: CGFloat = 1.25

        let resultSize = CGSize(
            width: size.width / zoom,
            height: size.height / zoom
        )

        let result = NSImage(size: resultSize)

        result.lockFocus()

        // MARK: 1. Original X-ray

        let sourceRect = NSRect(
            origin: .zero,
            size: size
        )

        image.draw(
            in: NSRect(
                x: 0,
                y: 0,
                width: resultSize.width,
                height: resultSize.height
            ),
            from: sourceRect,
            operation: .sourceOver,
            fraction: 1.0
        )

        // Annotation styling is scaled for the native-resolution image.
        let scale = min(size.width, size.height) / 1000.0

        let segmentationLineWidth = max(2.0, 2.0 * scale)
        let boxLineWidth = max(3.0, 2.0 * scale)
        let fontSize = max(18.0, 10.0 * scale)

        let labelHorizontalPadding = max(5.0, 5.0 * scale)
        let labelVerticalPadding = max(3.0, 3.0 * scale)
        let labelOffset = max(4.0, 4.0 * scale)

        // MARK: 2. Segmentation

        for (key, points) in segmentationContours {
            drawSegmentationContour(
                points: points,
                key: key,
                imageSize: size,
                outputSize: resultSize,
                lineWidth: segmentationLineWidth,
                opacity: segmentationOpacity
            )
        }

        // MARK: 3. Bounding boxes + labels

        for annotation in annotations {

            let rect = annotation.rect

            let boxRect = NSRect(
                x: rect.minX * resultSize.width,
                y: (1 - rect.maxY) * resultSize.height,
                width: rect.width * resultSize.width,
                height: rect.height * resultSize.height
            )

            // Bounding box
            annotation.color.nsColor.setStroke()

            let path = NSBezierPath(rect: boxRect)
            path.lineWidth = boxLineWidth
            path.stroke()

            // Label
            if showLabels {
                let text = "\(annotation.title) (\(annotation.score))"

                let attributes: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(
                        ofSize: fontSize,
                        weight: .semibold
                    ),
                    .foregroundColor: NSColor.white
                ]

                let attributedText = NSAttributedString(
                    string: text,
                    attributes: attributes
                )

                let textSize = attributedText.size()

                let labelRect = NSRect(
                    x: boxRect.minX,
                    y: boxRect.maxY + labelOffset,
                    width: textSize.width
                        + labelHorizontalPadding * 2,
                    height: textSize.height
                        + labelVerticalPadding * 2
                )

                // Label background
                annotation.color.nsColor.setFill()
                NSBezierPath(rect: labelRect).fill()

                // Label text
                attributedText.draw(
                    at: NSPoint(
                        x: labelRect.minX + labelHorizontalPadding,
                        y: labelRect.minY + labelVerticalPadding
                    )
                )
            }
        }

        result.unlockFocus()

        return result
    }

    // MARK: - Segmentation

    private static func drawSegmentationContour(
        points: [[Double]],
        key: String,
        imageSize: CGSize,
        outputSize: CGSize,
        lineWidth: CGFloat,
        opacity: CGFloat
    ) {
        guard let first = points.first,
              first.count >= 2
        else {
            return
        }

        let color = segmentationColor(for: key)
        let path = NSBezierPath()

        let scaleX = outputSize.width / imageSize.width
        let scaleY = outputSize.height / imageSize.height

        let firstPoint = NSPoint(
            x: CGFloat(first[0]) * scaleX,
            y: outputSize.height
                - CGFloat(first[1]) * scaleY
        )

        path.move(to: firstPoint)

        for point in points.dropFirst() {
            guard point.count >= 2 else {
                continue
            }

            path.line(
                to: NSPoint(
                    x: CGFloat(point[0]) * scaleX,
                    y: outputSize.height
                        - CGFloat(point[1]) * scaleY
                )
            )
        }

        path.close()

        color.withAlphaComponent(opacity).setFill()
        path.fill()

        color.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }

    private static func segmentationColor(
        for key: String
    ) -> NSColor {

        switch key.lowercased() {
        case "lung_right":
            return .cyan

        case "lung_left":
            return .blue

        case "heart":
            return .systemPink

        default:
            return .green
        }
    }
}

extension Color {

    var nsColor: NSColor {
        NSColor(self)
    }
}
