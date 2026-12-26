//
//  ToolboxButton.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

//
//  ToolboxButton.swift
//  DALX
//

import SwiftUI

struct ToolboxButton: View {

    let tool: ViewerTool

    @Binding var selection: ViewerTool

    let onDownload: (() -> Void)?

    @State private var isHovered = false

    var isActiveOverride: Bool? = nil

    private var isSelected: Bool {

        isActiveOverride
        ?? (selection == tool)
    }

    var body: some View {

        Button {

            if tool == .download {

                onDownload?()

            } else {

                selection = tool
            }

        } label: {

            Image(
                systemName: tool.icon
            )
            .font(
                .system(
                    size: 16,
                    weight: .medium
                )
            )
            .foregroundStyle(
                isSelected
                ? .white
                : .white.opacity(0.7)
            )
            .frame(
                width: 40,
                height: 34
            )
            .background {

                RoundedRectangle(
                    cornerRadius: 15
                )
                .fill(
                    isSelected
                    ? Color.blue
                    : isHovered
                        ? Color.white.opacity(0.15)
                        : Color.clear
                )
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering in

            withAnimation(
                .easeInOut(
                    duration: 0.15
                )
            ) {

                isHovered = hovering
            }
        }
        .help(tool.tooltip)
    }
}

private extension ViewerTool {

    var tooltip: String {

        switch self {

        case .pointer:
            return "Pointer"

        case .pan:
            return "Pan"

        case .zoomIn:
            return "Zoom In"

        case .zoomOut:
            return "Zoom Out"

        case .measurement:
            return "Measurement"

        case .windowLevel:
            return "Invert"

        case .roi:
            return "ROI"

        case .fitReset:
            return "Reset"

        case .layers:
            return "Layers"

        case .splitHorizontal:
            return "Horizontal Split"

        case .splitVertical:
            return "Vertical Split"

        case .download:
            return "Export"
        }
    }
}
