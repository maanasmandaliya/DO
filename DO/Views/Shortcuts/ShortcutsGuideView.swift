import SwiftUI
import AppIntents

/// Explains how to put DO on the Action Button and Back Tap.
///
/// Apps can't take over the Action Button or Back Tap directly. Both run a Shortcut
/// that the user picks, and DO provides those Shortcuts through App Intents.
struct ShortcutsGuideView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    intro

                    GuideCard(
                        icon: "button.vertical.left.press",
                        title: "Action Button",
                        subtitle: "iPhone 15 Pro and later",
                        steps: [
                            "Open **Settings → Action Button**.",
                            "Swipe to **Shortcut**, then tap **Choose a Shortcut**.",
                            "Under **DO**, pick **Add Task**. iOS asks for the task text and you never leave what you're doing.",
                            "Prefer DO's own screen with date chips? Pick **Quick Add in DO** instead.",
                        ]
                    )

                    GuideCard(
                        icon: "hand.tap",
                        title: "Back Tap",
                        subtitle: "Double or triple tap the back of your iPhone",
                        steps: [
                            "Open the **Shortcuts** app, tap **+**, add DO's **Add Task** action and name it “Add to DO”.",
                            "Open **Settings → Accessibility → Touch → Back Tap**.",
                            "Choose **Double Tap** or **Triple Tap**.",
                            "Scroll to **Shortcuts** and select **Add to DO**.",
                        ]
                    )

                    actionsCard

                    SiriTipView(intent: AddTaskIntent(), isVisible: .constant(true))
                        .siriTipViewStyle(.automatic)

                    Color.clear.frame(height: 40)
                }
                .padding(.horizontal, 16)
            }
            .background { AmbientBackground() }
            .navigationTitle("Shortcuts")
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "bolt.fill")
                .font(.title2)
                .foregroundStyle(DO.accentGradient)
            Text("Capture without opening DO")
                .font(DO.display(22, weight: .semibold))
            Text("Every DO action is a system Shortcut. Put one on your Action Button or Back Tap, and your Lock Screen list updates as soon as the task is saved.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ShortcutsLink()
                .shortcutsLinkStyle(.automaticOutline)
                .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(title: "Available actions")
            action("plus.circle.fill", "Add Task", "Prompts for text and saves it. Optional due date.")
            action("square.and.pencil", "Quick Add in DO", "Opens DO's quick-add screen.")
            action("checkmark.circle", "Complete Next Task", "Checks off the top of your list.")
            action("checklist.checked", "Complete Task", "Pick a specific task to complete.")
            action("list.bullet", "Get Pending Tasks", "Reads out what's left, or passes it to other actions.")
            action("lock.iphone", "Show / Hide on Lock Screen", "Starts or ends the Live Activity.")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func action(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(DO.accent)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct GuideCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let steps: [LocalizedStringKey]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(DO.accentGradient, in: .rect(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(DO.accent.opacity(0.15)))
                            .foregroundStyle(DO.accent)
                        Text(step)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}
