//
//  AnnotationBox.swift
//  DALX
//

import SwiftUI

struct AnnotationBox: View {

    let annotation: Annotation

    var isHovered: Bool = false
    var showBoundingBox: Bool = true
    var showLabel: Bool = true

    private var isUnconfirmed: Bool {
        annotation.verdict == "unconfirmed"
    }

    var body: some View {
        ZStack(alignment: .topLeading) {

            if showBoundingBox {
                if annotation.isExploratory {
                    // Exploratory: below the reporting threshold, surfaced for
                    // inspection only -- dotted and dim, never the same weight
                    // as a reported finding.
                    Rectangle()
                        .stroke(
                            annotation.color,
                            style: StrokeStyle(lineWidth: isHovered ? 2.5 : 1.5, dash: [2, 3])
                        )
                        .background(
                            isHovered
                            ? annotation.color.opacity(0.10)
                            : Color.clear
                        )
                } else if isUnconfirmed {
                    // Unconfirmed: original classification color, dashed border.
                    Rectangle()
                        .stroke(
                            annotation.color,
                            style: StrokeStyle(lineWidth: isHovered ? 3 : 2, dash: [6, 3])
                        )
                        .background(
                            isHovered
                            ? annotation.color.opacity(0.18)
                            : annotation.color.opacity(0.05)
                        )
                } else {
                    // Confirmed, or never audited: original classification
                    // color, solid border.
                    Rectangle()
                        .stroke(
                            annotation.color,
                            lineWidth: isHovered ? 3 : 2
                        )
                        .background(
                            isHovered
                            ? annotation.color.opacity(0.15)
                            : Color.clear
                        )
                }
            }

            if showLabel && !annotation.isExploratory {
                HStack(spacing: 3) {
                    if isUnconfirmed {
                        Image(systemName: "questionmark.circle.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.white)
                    }

                    Text("\(annotation.title) (\(annotation.score))")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(
                    annotation.color.opacity(isHovered ? 1.0 : 0.8)
                )
                .cornerRadius(3)
                .fixedSize()
                .offset(x: 0, y: -20)
            } else if showLabel && annotation.isExploratory && isHovered {
                // Exploratory boxes get a label only on hover -- an
                // app-appropriate addition over the static harness, which
                // simply never labels them.
                Text("\(annotation.title) (\(annotation.score))")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(annotation.color.opacity(0.6))
                    .cornerRadius(3)
                    .fixedSize()
                    .offset(x: 0, y: -18)
            }
        }
    }
}
