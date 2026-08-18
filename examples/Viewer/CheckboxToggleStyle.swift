//
//  CheckboxToggleStyle.swift
//  DALX
//
//  Created by Rosamond Patricia Selamat Lie on 18/08/26.
//

import SwiftUI

struct CheckboxToggleStyle: ToggleStyle {

    func makeBody(
        configuration: Configuration
    ) -> some View {

        Button {

            configuration.isOn.toggle()

        } label: {

            HStack(spacing: 8) {

                Image(
                    systemName:
                        configuration.isOn
                        ? "checkmark.square.fill"
                        : "square"
                )
                .foregroundColor(
                    configuration.isOn
                    ? Color.dalxAccent
                    : Color.white.opacity(0.35)
                )
                .font(
                    .system(size: 13)
                )

                configuration.label

                Spacer()
            }
        }
        .buttonStyle(.plain)
    }
}
