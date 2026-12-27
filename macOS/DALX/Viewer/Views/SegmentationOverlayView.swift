//
//  SegmentationOverlayView.swift
//  DALX
//
//  Created by Rosamond Patricia Selamat Lie on 18/08/26.

//
//  SegmentationOverlayView.swift
//  DALX
//

import SwiftUI

struct SegmentationOverlayView: View {

    @ObservedObject var viewModel: ViewerViewModel

    let imageSize: CGSize
    let displaySize: CGSize

    var body: some View {
        let activeLayers = viewModel.layerManager.activeSegmentationLayers
        ZStack {
            ForEach(
                Array(viewModel.segmentationContours.keys),
                id: \.self
            ) { key in

                if activeLayers.contains(where: { $0.caseInsensitiveCompare(displayName(for: key)) == .orderedSame }),
                let points = viewModel.segmentationContours[key] {

                    contourView(
                        points: points,
                        key: key
                    )
                }
            }
        }
        .frame(
            width: displaySize.width,
            height: displaySize.height
        )
    }

    @ViewBuilder
    private func contourView(
        points: [[Double]],
        key: String
    ) -> some View {

        let color = color(for: key)

        Path { path in

            guard let first = points.first,
                  first.count >= 2
            else {
                return
            }

            let firstPoint = CGPoint(
                x: first[0] / imageSize.width * displaySize.width,
                y: first[1] / imageSize.height * displaySize.height
            )

            path.move(to: firstPoint)

            for point in points.dropFirst() {

                guard point.count >= 2 else {
                    continue
                }

                path.addLine(
                    to: CGPoint(
                        x: point[0] / imageSize.width * displaySize.width,
                        y: point[1] / imageSize.height * displaySize.height
                    )
                )
            }

            path.closeSubpath()
        }
        .fill(
            color.opacity(
                viewModel.layerManager.segmentationOpacity
            )
        )
        .overlay {
            Path { path in

                guard let first = points.first,
                      first.count >= 2
                else {
                    return
                }

                let firstPoint = CGPoint(
                    x: first[0] / imageSize.width * displaySize.width,
                    y: first[1] / imageSize.height * displaySize.height
                )

                path.move(to: firstPoint)

                for point in points.dropFirst() {

                    guard point.count >= 2 else {
                        continue
                    }

                    path.addLine(
                        to: CGPoint(
                            x: point[0] / imageSize.width * displaySize.width,
                            y: point[1] / imageSize.height * displaySize.height
                        )
                    )
                }

                path.closeSubpath()
            }
            .stroke(
                color,
                style: StrokeStyle(
                    lineWidth: 2
                )
            )
        }
    }

    private func displayName(
        for key: String
    ) -> String {

        switch key.lowercased() {

        case "lung_right":
            return "Lung Right"

        case "lung_left":
            return "Lung Left"

        case "heart":
            return "Heart"

        default:
            return key
                .replacingOccurrences(
                    of: "_",
                    with: " "
                )
                .capitalized
        }
    }

    private func color(
        for key: String
    ) -> Color {

        switch key.lowercased() {

        case "lung_right":
            return .cyan

        case "lung_left":
            return .blue

        case "heart":
            return .pink

        default:
            return .green
        }
    }
}
