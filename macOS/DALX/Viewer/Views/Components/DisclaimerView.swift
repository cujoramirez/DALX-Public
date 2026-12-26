//
//  DisclaimerView.swift
//  DALX
//

import SwiftUI

struct DisclaimerView: View {

    // 1. State to track if the text is expanded or hidden
    @State private var isExpanded: Bool = false

    var body: some View {

        // 2. Wrap in a plain button to make the entire block a clickable hit-target
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        }) {
            HStack(alignment: .top, spacing: 8) {

                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tokens.Palette.statusInvalid)
                    // Push the icon down slightly to perfectly align with the top text
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {

                    // MARK: - Primary Header
                    HStack(spacing: 6) {
                        Text("RESEARCH USE ONLY — NOT FOR CLINICAL USE.")
                            .font(.system(size: 10.5, weight: .bold)) // Bolder for hierarchy
                            .foregroundStyle(.white.opacity(0.88))

                        Spacer(minLength: 8)

                        // HIG Affordance: Chevron indicates it can be expanded/collapsed
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.top, 1.5)
                    }

                    // MARK: - Secondary Body (Progressive Disclosure)
                    if isExpanded {
                        Text("DALX produces geometric measurements for research purposes.\nIt does not diagnose and must not inform patient care.")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65)) // Dimmer to establish hierarchy
                            .multilineTextAlignment(.leading)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            // Fades and slides down smoothly
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.leading, 11)
            .padding(.trailing, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Slightly brighten the background when expanded for focus
            .background(Color.white.opacity(isExpanded ? 0.06 : 0.04))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Tokens.Palette.statusInvalid)
                    .frame(width: 2.5)
            }
        }
        .buttonStyle(.plain)
        // Ensures the empty space in the HStack is still clickable
        .contentShape(Rectangle())
    }
}
