//
//  ImageSidebarView.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct ImageSidebarView: View {

    // MARK: - View Model

    @ObservedObject var viewModel: ViewerViewModel

    // MARK: - Rename State

    @State private var renamingImageID: UUID?
    @State private var renameText: String = ""

    // MARK: - Selection State

    @State private var isMultiSelectMode = false
    @State private var isDropTargeted = false

    // MARK: - Body

    var body: some View {

        VStack(spacing: 0) {

            // MARK: - Sidebar Header
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "lungs.fill").foregroundStyle(.cyan)
                Text("DALX").font(.title2.bold())
            }
            .padding(.horizontal, 12)
            .padding(.top, 18)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(Color.dalxBorder)
                .frame(height: 1)

            // MARK: Image List

            if viewModel.images.isEmpty {

                Spacer()

            } else {

                ScrollView {

                    LazyVStack(
                        spacing: 12
                    ) {

                        ForEach(
                            Array(
                                viewModel.images.enumerated()
                            ),
                            id: \.element.id
                        ) { index, image in

                            thumbnailView(
                                image: image,
                                index: index + 1
                            )
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 12)
                }
            }

            Spacer()

            // MARK: Bottom Actions

            if isMultiSelectMode {

                multiSelectActions

            } else {

                importButton
            }
        }
        // MARK: - ORIGINAL SIZE RESTORED
        // This locks the sidebar back to its strict width
        .frame(width: 190)
        .background(Color.dalxPanel)
        .overlay(alignment: .trailing) {

            Rectangle()
                .fill(Color.dalxBorder)
                .frame(width: 1)
        }
    }
    // MARK: - Thumbnail

    @ViewBuilder
    private func thumbnailView(
        image: MedicalImage,
        index: Int
    ) -> some View {

        ImageThumbnailView(
            image: image,
            index: index,

            isSelected:
                isMultiSelectMode
                ? viewModel.selectedImageIDs.contains(image.id)
                : viewModel.selectedImageID == image.id,

            isMultiSelectMode:
                isMultiSelectMode,

            isAnalyzing:
                false,

            isQueued:
                false,

            hasAIResults:
                viewModel.aiDataCache[image.id] != nil,

            isRenaming:
                renamingImageID == image.id,

            renameText:
                $renameText,

            onCommitRename: {
                commitRename(image)
            },

            onCancelRename: {
                cancelRename()
            }
        )
        .onTapGesture {

            handleThumbnailTap(
                image
            )
        }
        .contextMenu {

            ImageContextMenu(

                isMultiSelectMode:
                    isMultiSelectMode,

                canRename:
                    !isMultiSelectMode
                    && viewModel.selectedImageIDs.count <= 1,

                canDelete:
                    !viewModel.selectedImageIDs.isEmpty,

                onRename: {

                    startRename(image)
                },

                onToggleMultiSelect: {

                    toggleMultiSelect(
                        from: image
                    )
                },

                onDelete: {

                    deleteFromContextMenu(
                        image
                    )
                }
            )
        }
    }

    // MARK: - Thumbnail Interaction

    private func handleThumbnailTap(
        _ image: MedicalImage
    ) {

        // Finish an active rename before
        // handling another thumbnail interaction.
        if renamingImageID != nil {
            commitCurrentRename()
        }

        if isMultiSelectMode {

            viewModel.toggleImageSelection(
                image
            )

        } else {

            viewModel.selectImage(
                image
            )
        }
    }

    // MARK: - Multi Selection

    private func toggleMultiSelect(
        from image: MedicalImage
    ) {

        if renamingImageID != nil {
            cancelRename()
        }

        isMultiSelectMode = true

        viewModel.clearImageSelection()

        viewModel.toggleImageSelection(
            image
        )
    }

    private func exitMultiSelectMode() {

        isMultiSelectMode = false

        viewModel.clearImageSelection()
    }

    private func deleteFromContextMenu(
        _ image: MedicalImage
    ) {

        // If the right-clicked image is not
        // currently selected, make it the only
        // selected image.
        viewModel.selectImageForContextMenu(
            image
        )

        viewModel.deleteSelectedImages()

        // Leave multi-selection mode after deletion.
        isMultiSelectMode = false
    }

    // MARK: - Rename

    private func startRename(
        _ image: MedicalImage
    ) {

        guard !isMultiSelectMode else {
            return
        }

        renamingImageID = image.id
        renameText = image.name
    }

    private func commitRename(
        _ image: MedicalImage
    ) {

        let trimmedName = renameText
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        guard !trimmedName.isEmpty else {
            cancelRename()
            return
        }

        viewModel.renameImage(
            image,
            to: trimmedName
        )

        renamingImageID = nil
        renameText = ""
    }

    private func commitCurrentRename() {

        guard let renamingImageID else {
            return
        }

        guard let image = viewModel.images.first(
            where: {
                $0.id == renamingImageID
            }
        ) else {

            cancelRename()
            return
        }

        commitRename(image)
    }

    private func cancelRename() {

        renamingImageID = nil
        renameText = ""
    }

    // MARK: - Import Button

    private var importButton: some View {
        Button("Restore demo cases", systemImage: "arrow.counterclockwise") {
            viewModel.loadExamples()
        }.padding(12).help("Reset synthetic cases and clear manual marks")
    }
    // MARK: - Multi Selection Actions

    private var multiSelectActions: some View {

        HStack(spacing: 8) {

            Button {

                exitMultiSelectMode()

            } label: {

                Text("Cancel")
                    .font(
                        .system(
                            size: 13,
                            weight: .medium
                        )
                    )
                    .foregroundStyle(.white)
                    .frame(
                        maxWidth: .infinity
                    )
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(
                                Color.white.opacity(0.06)
                            )
                    )
                    .overlay(
                        Capsule()
                            .stroke(
                                Color.white.opacity(0.12)
                            )
                    )
            }
            .buttonStyle(.plain)

            Button {

                viewModel.deleteSelectedImages()

                exitMultiSelectMode()

            } label: {

                Image(systemName: "trash")
                    .font(
                        .system(
                            size: 15,
                            weight: .medium
                        )
                    )
                    .foregroundStyle(.white)
                    .frame(
                        width: 42
                    )
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(
                                viewModel.selectedImageIDs.isEmpty
                                ? Color.white.opacity(0.04)
                                : Color.red.opacity(0.75)
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(
                viewModel.selectedImageIDs.isEmpty
            )
        }
        .padding(10)
    }

}
