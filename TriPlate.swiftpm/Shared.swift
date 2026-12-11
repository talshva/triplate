import SwiftUI

enum Theme {
    static let asphalt = Color(red: 0.13, green: 0.14, blue: 0.17)
    static let panel = Color(red: 0.19, green: 0.21, blue: 0.25)
    static let line = Color(red: 0.33, green: 0.36, blue: 0.42)
    static let plate = Color(red: 0.98, green: 0.79, blue: 0.02)
    static let signBlue = Color(red: 0.11, green: 0.30, blue: 0.64)
    static let go = Color(red: 0.25, green: 0.78, blue: 0.47)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let chalk = Color(red: 0.95, green: 0.94, blue: 0.90)
    static let muted = Color(red: 0.68, green: 0.70, blue: 0.75)
}

/// An Israeli plate: blue band, yellow field, black digits. The groups that count for the game are boxed.
struct PlateView: View {
    let read: PlateRead
    let size: CGFloat

    var body: some View {
        let band = size * 0.62
        return HStack(spacing: size * 0.08) {
            ForEach(Array(read.groups.enumerated()), id: \.offset) { index, group in
                if index > 0 {
                    Text("-")
                        .font(.system(size: size * 0.8, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.ink)
                }
                Text(group)
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, size * 0.08)
                    .overlay(
                        Rectangle()
                            .stroke(Theme.ink, lineWidth: max(1.5, size * 0.06))
                            .opacity(read.countingFlags[index] ? 1 : 0)
                    )
            }
        }
        .padding(.leading, band + size * 0.3)
        .padding(.trailing, size * 0.3)
        .padding(.vertical, size * 0.14)
        .background(Theme.plate)
        .overlay(alignment: .leading) {
            ZStack {
                Theme.signBlue
                Text("IL")
                    .font(.system(size: size * 0.3, weight: .bold))
                    .foregroundColor(.white)
            }
            .frame(width: band)
        }
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.07)))
        .fixedSize()
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A plate that shows only a three-digit number: the target, or a found number on a card.
struct NumberPlate: View {
    let text: String
    let size: CGFloat

    var body: some View {
        let band = size * 0.5
        return Text(text)
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundColor(Theme.ink)
            .padding(.leading, band + size * 0.3)
            .padding(.trailing, size * 0.3)
            .padding(.vertical, size * 0.1)
            .background(Theme.plate)
            .overlay(alignment: .leading) {
                ZStack {
                    Theme.signBlue
                    Text("IL")
                        .font(.system(size: max(8, size * 0.22), weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: band)
            }
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.06)))
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Picks the Hebrew or the English wording.
struct Wording {
    let he: Bool
    func callAsFunction(_ hebrew: String, _ english: String) -> String { he ? hebrew : english }
}

/// The game's logo: a black 999 on a yellow plate with a black outline.
struct LogoPlate: View {
    let size: CGFloat

    var body: some View {
        Text("999")
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundColor(Theme.ink)
            .padding(.horizontal, size * 0.35)
            .padding(.vertical, size * 0.08)
            .background(Theme.plate)
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(2, size * 0.1)).padding(2))
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
    }
}
