import SwiftUI

/// A yes-or-no question over the whole screen: its text follows the language's side, and a tap outside is a no.
struct Question: Identifiable {
    /// Windows that open over the tabs show their own questions; the page under them doesn't.
    enum Place { case tabs, settings, player, map }

    let id = UUID()
    var place = Place.tabs
    /// Something is lost: the yes is red.
    var destructive = false
    let title: String
    let text: String
    let yes: String
    let no: String
    let action: () -> Void
}

final class Asking: ObservableObject {
    static let shared = Asking()
    @Published var question: Question?
}

/// The box in the middle. A tap outside it is a no.
struct QuestionView: View {
    var place = Question.Place.tabs
    @ObservedObject private var asking = Asking.shared

    var body: some View {
        ZStack {
            if let question = asking.question, question.place == place {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { asking.question = nil }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(question.title)
                        .font(.title3.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if !question.text.isEmpty {
                        Text(question.text)
                            .font(.subheadline)
                            .foregroundColor(Theme.chalk.opacity(0.8))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 10) {
                        Button {
                            asking.question = nil
                            question.action()
                        } label: {
                            Text(question.yes)
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundColor(question.destructive ? .white : Theme.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(question.destructive ? Color.red : Theme.plate)
                        }
                        Button { asking.question = nil } label: {
                            Text(question.no)
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundColor(Theme.chalk)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                                .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
                .padding(.horizontal, 28)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.16), value: asking.question?.id)
        // A window closed with its question still open takes the question with it.
        .onDisappear { if asking.question?.place == place { asking.question = nil } }
    }
}
