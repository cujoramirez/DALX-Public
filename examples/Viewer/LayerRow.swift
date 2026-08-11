//
//  LayerRow.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//


import SwiftUI

struct LayerRow: View {

    let title: String
    let isVisible: Bool
    let onToggle: () -> Void

    init(
        title: String,
        isVisible: Bool = true,
        onToggle: @escaping () -> Void = {}
    ) {
        self.title = title
        self.isVisible = isVisible
        self.onToggle = onToggle
    }

    var body: some View {

        Button {

            onToggle()

        } label: {

            HStack(spacing: 8) {

                Image(
                    systemName:
                        isVisible
                        ? "checkmark.square.fill"
                        : "square"
                )
                .foregroundStyle(
                    isVisible
                    ? Color.dalxAccent
                    : Color.white.opacity(0.5)
                )

                Text(title)
                    .font(
                        .system(
                            size: 13,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(.white)

                Spacer()
            }
        }
        .buttonStyle(.plain)
    }
}