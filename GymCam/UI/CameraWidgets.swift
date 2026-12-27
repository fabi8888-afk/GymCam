import SwiftUI

enum CameraTheme {
    static let accent = Color(red: 1, green: 0.72, blue: 0.28)
    static let panel = Color(white: 0.075)
    static let raised = Color(white: 0.14)
}

func decimal(_ value: Double, digits: Int = 1) -> String {
    value.formatted(.number.locale(Locale(identifier: "de_DE")).precision(.fractionLength(0...digits)))
}

func evLabel(_ value: Double) -> String {
    (value > 0 ? "+" : "") + decimal(value) + " EV"
}

func shutterLabel(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds > 0 else { return "–" }
    return seconds < 1 ? "1/\(Int((1 / seconds).rounded())) s" : decimal(seconds, digits: 2) + " s"
}

struct IconControl: View {
    let symbol: String
    let title: String
    var highlighted = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .foregroundStyle(highlighted ? CameraTheme.accent : .white)
        .accessibilityLabel(title)
    }
}

struct AdjustSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0.01
    var logarithmic = false
    var display: (Double) -> String = { decimal($0, digits: 2) }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                Spacer()
                Text(display(value)).monospacedDigit().foregroundStyle(.secondary)
            }
            if range.upperBound > range.lowerBound {
                if logarithmic && range.lowerBound > 0 {
                    Slider(value: Binding(get: {
                        log2(value.cameraBounded(to: range))
                    }, set: { value = exp2($0).cameraBounded(to: range) }),
                    in: log2(range.lowerBound)...log2(range.upperBound))
                    .accessibilityLabel(title)
                    .accessibilityValue(display(value))
                } else {
                    Slider(value: Binding(get: { value.cameraBounded(to: range) }, set: { value = $0 }),
                           in: range, step: min(step, range.upperBound - range.lowerBound))
                    .accessibilityLabel(title)
                    .accessibilityValue(display(value))
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct ChoicePicker<Option: CameraChoice>: View {
    let title: String
    @Binding var selection: Option
    let choices: [Option]

    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(choices, id: \.self) { Text($0.label).tag($0) }
        }
    }
}

struct SheetFrame<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") { dismiss() }.accessibilityIdentifier("sheetDone")
                    }
                }
        }
        .preferredColorScheme(.dark)
        .tint(CameraTheme.accent)
    }
}

struct ThirdsGrid: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for third in [CGFloat(1) / 3, CGFloat(2) / 3] {
                path.move(to: CGPoint(x: rect.width * third, y: 0))
                path.addLine(to: CGPoint(x: rect.width * third, y: rect.height))
                path.move(to: CGPoint(x: 0, y: rect.height * third))
                path.addLine(to: CGPoint(x: rect.width, y: rect.height * third))
            }
        }
    }
}

struct FocusBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            let arm: CGFloat = 12
            for x in [rect.minX, rect.maxX] {
                for y in [rect.minY, rect.maxY] {
                    path.move(to: CGPoint(x: x, y: y + (y == rect.minY ? arm : -arm)))
                    path.addLine(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + (x == rect.minX ? arm : -arm), y: y))
                }
            }
        }
    }
}
