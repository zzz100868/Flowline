import SwiftUI

/// Bound to a square that fits inside the donut, including at large hour totals.
struct DonutSummary: View {
    let seconds: TimeInterval
    let label: String
    let color: Color

    var body: some View {
        let minutes = Int(max(0, seconds) / 60)
        VStack(spacing: 3) {
            Text(label)
                .font(AppFonts.body(10, weight: .medium)).foregroundStyle(color)
                .lineLimit(1).truncationMode(.middle)
            if minutes >= 60 {
                Text("\(minutes / 60)小时")
                    .font(AppFonts.body(18, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text("\(minutes % 60)分钟")
                    .font(AppFonts.body(11)).foregroundStyle(Palette.secondaryText)
                    .lineLimit(1)
            } else {
                Text("\(minutes)分钟")
                    .font(AppFonts.body(18, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.55)
            }
        }
        .foregroundStyle(Palette.text).monospacedDigit()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label)，\(minutes / 60)小时\(minutes % 60)分钟")
    }
}
