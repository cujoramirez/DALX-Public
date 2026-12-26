//
//  ToolboxView.swift
//

import SwiftUI

struct ToolboxView: View {

    @Binding var selectedTool: ViewerTool
    var layoutMode: ViewerViewModel.LayoutMode
    let onExport: () -> Void

    var body: some View {

        HStack(spacing: 1) {
            // MARK: - Editing Tools
            Group {
                ToolboxButton(tool: .pointer, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .pan, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .zoomIn, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .zoomOut, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .measurement, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .windowLevel, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .roi, selection: $selectedTool, onDownload: nil)
                ToolboxButton(tool: .fitReset, selection: $selectedTool, onDownload: nil)
            }

            Divider()
                .frame(height: 16)
                .padding(.horizontal, 1)

            // MARK: - View Modes
            Group {
                ToolboxButton(tool: .splitHorizontal, selection: $selectedTool, onDownload: nil, isActiveOverride: layoutMode == .splitHorizontal)
                ToolboxButton(tool: .splitVertical, selection: $selectedTool, onDownload: nil, isActiveOverride: layoutMode == .splitVertical)
            }

            Divider()
                .frame(height: 16)
                .padding(.horizontal, 1)

            // MARK: - Export / Action
            ToolboxButton(tool: .download, selection: $selectedTool, onDownload: onExport)
        }
        .padding(5)
        .frame(height: 44)
        .background(Color(NSColor.darkGray).opacity(0.95))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
    }
}
