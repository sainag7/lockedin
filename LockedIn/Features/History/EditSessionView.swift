import SwiftData
import SwiftUI

/// Fix a session's times by hand: when it started and ended, and when the phone was really locked.
struct EditSessionView: View {
    let session: StudySession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: SessionDraft
    private let original: SessionDraft

    init(session: StudySession) {
        self.session = session
        let draft = SessionDraft(session: session)
        _draft = State(initialValue: draft)
        original = draft
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TimelineBar(timeline: draft.timeline)
                        .padding(.vertical, 6)
                } footer: {
                    if let problem = draft.problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Palette.danger)
                    }
                }

                Section("Session") {
                    DatePicker("Started", selection: $draft.startedAt, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("Ended", selection: $draft.endedAt, in: draft.startedAt..., displayedComponents: [.date, .hourAndMinute])
                }

                Section {
                    ForEach($draft.stretches) { $stretch in
                        StretchRow(stretch: $stretch)
                    }
                    .onDelete { draft.stretches.remove(atOffsets: $0) }

                    Button {
                        withAnimation { draft.addStretch() }
                    } label: {
                        Label("Add locked time", systemImage: "plus.circle.fill")
                    }
                    Button {
                        withAnimation { draft.lockWholeSession() }
                    } label: {
                        Label("Count it all as locked in", systemImage: "lock.fill")
                    }
                } header: {
                    Text("Locked in")
                } footer: {
                    Text(stretchesFooter)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
            .navigationTitle("Edit Times")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(draft.problem != nil || draft == original)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(draft != original)
    }

    private var stretchesFooter: String {
        var text = "Gaps between locked stretches count as time on your phone. Swipe a stretch to remove it."
        if draft.hasLockedTimeOutsideSession {
            text += " Locked time before the start or after the end won't count."
        }
        return text
    }

    private func save() {
        draft.apply(to: session, in: context)
        try? context.save()
        dismiss()
    }
}

private struct StretchRow: View {
    @Binding var stretch: SessionDraft.Stretch

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(Palette.accent).frame(width: 8, height: 8)
            DatePicker("Locked from", selection: $stretch.start, displayedComponents: .hourAndMinute)
                .labelsHidden()
            Text("–").foregroundStyle(Palette.textTertiary)
            DatePicker("Locked until", selection: $stretch.end, displayedComponents: .hourAndMinute)
                .labelsHidden()
            Spacer(minLength: 4)
            Text(DurationText.short(stretch.duration))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(stretch.end > stretch.start ? Palette.textSecondary : Palette.danger)
        }
    }
}
