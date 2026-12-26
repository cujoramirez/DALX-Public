//
//  ImageThumbnailView.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import SwiftUI

struct ImageThumbnailView: View {

    // MARK: - Input

    let image: MedicalImage
    let index: Int

    let isSelected: Bool
    let isMultiSelectMode: Bool
    var isAnalyzing: Bool = false
    var isQueued: Bool = false
    var hasAIResults: Bool = false

    let isRenaming: Bool

    @Binding var renameText: String

    let onCommitRename: () -> Void
    let onCancelRename: () -> Void

    // MARK: - Focus

    @FocusState private var isRenameFieldFocused: Bool

    // MARK: - Body

    var body: some View {

        VStack(
            alignment: .leading,
            spacing: 5
        ) {

            // MARK: Title

            if isRenaming {

                TextField(
                    "",
                    text: $renameText
                )
                .textFieldStyle(.plain)
                .font(
                    .system(
                        size: 11,
                        weight: .medium
                    )
                )
                .foregroundStyle(.white)
                .lineLimit(1)
                .focused(
                    $isRenameFieldFocused
                )
                .onSubmit {

                    onCommitRename()
                }
                .onExitCommand {

                    onCancelRename()
                }
                .onAppear {

                    isRenameFieldFocused = true
                }

            } else {

                Text(image.name)
                    .font(
                        .system(
                            size: 11,
                            weight: .medium
                        )
                    )
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }

            // MARK: - Image

            ZStack {

                Color.black

                if let nsImage = image.image {

                    Image(nsImage: nsImage)
                        .resizable()
                        // Thumbnails are the most extreme downscale in the app
                        // (a ~2500px study into ~100px), where unfiltered
                        // resampling aliases worst.
                        .interpolation(.high)
                        .antialiased(true)
                        .scaledToFit()
                }

                // MARK: AI Status Overlay
                if isAnalyzing {
                    ZStack {
                        Color.black.opacity(0.45)

                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)

                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                HStack(spacing: 3) {
                                    ProgressView()
                                        .controlSize(.mini)
                                        .tint(.white)
                                    Text("DALX…")
                                        .font(.system(size: 7.5, weight: .bold))
                                }
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(Color.dalxAccent.opacity(0.9))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                                .padding(4)
                            }
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 2)
                            .strokeBorder(Color.dalxAccent, lineWidth: 2)
                    )
                    .transition(.opacity)
                } else if hasAIResults && !isMultiSelectMode {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 2.5) {
                                Image(systemName: "square.grid.2x2")
                                    .font(.system(size: 7, weight: .bold))
                                Text("DEMO")
                                    .font(.system(size: 7, weight: .heavy))
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.dalxAccent.opacity(0.85))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .padding(4)
                        }
                    }
                    .transition(.opacity)
                } else if isQueued && !hasAIResults && !isMultiSelectMode {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 2) {
                                Image(systemName: "clock")
                                    .font(.system(size: 6.5, weight: .semibold))
                                Text("Queued")
                                    .font(.system(size: 7, weight: .medium))
                            }
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1.5)
                            .background(Color.black.opacity(0.65))
                            .foregroundStyle(.white.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .padding(4)
                        }
                    }
                    .transition(.opacity)
                }

                // MARK: Multi Selection Indicator

                if isMultiSelectMode {

                    VStack {
                        HStack {
                            Image(
                                systemName:
                                    isSelected
                                    ? "checkmark.circle.fill"
                                    : "circle"
                            )
                            .font(
                                .system(
                                    size: 18,
                                    weight: .medium
                                )
                            )
                            .foregroundStyle(
                                isSelected
                                ? Color.blue
                                : Color.white.opacity(0.85)
                            )

                            Spacer()
                        }

                        Spacer()
                    }
                    .padding(6)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isAnalyzing)
            .animation(.easeInOut(duration: 0.2), value: hasAIResults)
            .frame(height: 120)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: 2
                )
            )

            // MARK: Index

            Text("\(index)")
                .font(
                    .system(
                        size: 10
                    )
                )
                .foregroundStyle(
                    .white.opacity(0.6)
                )
        }
        .padding(4)
        .background(
            isSelected
            ? Color.white.opacity(0.12)
            : Color.clear
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: 4
            )
        )
    }
}
