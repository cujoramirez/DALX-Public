//
//  ImageContextMenu.swift
//  DALX
//
//  Created by Carolyn Santana on 12/08/26.
//

import SwiftUI

struct ImageContextMenu: View {

    // MARK: - State

    let isMultiSelectMode: Bool
    let canRename: Bool
    let canDelete: Bool

    // MARK: - Actions

    let onRename: () -> Void
    let onToggleMultiSelect: () -> Void
    let onDelete: () -> Void

    // MARK: - Body

    var body: some View {

        Group {

            Button {

                onRename()

            } label: {

                Label(
                    "Rename",
                    systemImage: "pencil"
                )
            }
            .disabled(!canRename)

            Divider()

            Button {

                onToggleMultiSelect()

            } label: {

                Label(
                    isMultiSelectMode
                    ? "Exit Multiple Selection"
                    : "Select Multiple",

                    systemImage:
                        isMultiSelectMode
                        ? "checkmark.circle.fill"
                        : "checkmark.circle"
                )
            }

            Button {

                onDelete()

            } label: {

                Label(
                    "Delete Selected",
                    systemImage: "trash"
                )
            }
            .disabled(!canDelete)
        }
    }
}
