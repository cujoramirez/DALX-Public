//
//  EmptyViewerView.swift
//  DALX
//

import SwiftUI

struct EmptyViewerView: View {

    // The action to trigger when the empty state is clicked
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {

                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 36, weight: .light))
                    // Uses your app's accent color when hovered
                    .foregroundStyle(isHovered ? Color.dalxAccent : .white.opacity(0.8))
                    .scaleEffect(isHovered ? 1.05 : 1.0)

                VStack(spacing: 6) {
                    Text("Restore demo cases")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)

                    Text("Synthetic geometry")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            // Creates a massive, generous hit target for the mouse
            .padding(.vertical, 60)
            .padding(.horizontal, 100)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(isHovered ? 0.04 : 0.02))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        isHovered ? Color.dalxAccent.opacity(0.6) : Color.white.opacity(0.15),
                        style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                    )
            )
            // Ensures the empty space inside the dashed box is fully clickable
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isHovered = hovering
            }
        }
    }
}
