//
//  ZoomMenu.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import SwiftUI

struct ZoomMenu: View {

    // MARK: - View Model

    @ObservedObject var viewModel: ViewerViewModel

    // MARK: - Zoom Options

    private let zoomOptions: [CGFloat] = [
        0.5,
        0.75,
        1.0,
        1.25,
        1.5,
        2.0
    ]

    // MARK: - Body

    var body: some View {

        Menu {

            // MARK: Zoom Options

            ForEach(
                zoomOptions,
                id: \.self
            ) { value in

                Button {

                    viewModel.setZoom(value)

                } label: {

                    Text(
                        "\(Int(value * 100))%"
                    )
                }
            }

            Divider()

            // MARK: Reset

            Button("Reset") {

                viewModel.resetZoom()
            }

        } label: {

            Text(
                "\(Int(viewModel.zoom * 100))%"
            )
            .font(
                .system(
                    size: 14,
                    weight: .medium
                )
            )
            .foregroundStyle(.white)
            .frame(
                width: 80,
                height: 44
            )
            .contentShape(
                Capsule()
            )
        }
        .menuStyle(.borderlessButton)
        .frame(
            width: 80,
            height: 44
        )
        .background(
            Capsule()
                .fill(
                    Color(NSColor.darkGray)
                        .opacity(0.95)
                )
        )
        .overlay(
            Capsule()
                .stroke(
                    Color.white.opacity(0.12),
                    lineWidth: 1
                )
        )
        .clipShape(
            Capsule()
        )
    }
}
