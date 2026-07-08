import SwiftUI

/// Add or edit an expense. Title and notes are handwritten; amounts and
/// split controls stay in the primary voice for legibility.
struct ExpenseFormView: View {
    let trip: Trip
    let existing: Expense?

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var model: ExpenseFormViewModel?

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                if let model {
                    formBody(model)
                } else {
                    ProgressView().tint(BBColor.onCobalt)
                }
            }
            .navigationTitle(existing == nil ? "New expense" : "Edit expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
            .onAppear {
                if model == nil {
                    model = ExpenseFormViewModel(
                        trip: trip,
                        existing: existing,
                        repository: appEnvironment.services.expenses
                    )
                }
            }
        }
    }

    @ViewBuilder
    func formBody(_ model: ExpenseFormViewModel) -> some View {
        @Bindable var model = model
        ScrollView {
            VStack(spacing: BBLayout.spacingM) {
                ReceiptFormSection("What was it") {
                    VStack(spacing: BBLayout.spacingM) {
                        HandwrittenTextField("Title", placeholder: "Shack lunch", text: $model.title, large: true)

                        VStack(alignment: .leading, spacing: BBLayout.spacingXS) {
                            Text("Amount (\(trip.currency.symbol))")
                                .receiptLabelStyle()
                            TextField("0.00", text: $model.amountText)
                                .font(BBFont.amountLarge)
                                .foregroundStyle(BBColor.ink)
                                .keyboardType(.decimalPad)
                                .tint(BBColor.cobalt)
                                .padding(.bottom, 4)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(BBColor.paperLine).frame(height: 1)
                                }
                        }

                        HStack {
                            Text("Category").receiptLabelStyle()
                            Spacer()
                            Picker("Category", selection: $model.category) {
                                ForEach(ExpenseCategory.allCases, id: \.self) { category in
                                    Label(category.rawValue, systemImage: category.symbolName).tag(category)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(BBColor.cobalt)
                        }

                        DatePicker("Date", selection: $model.date, displayedComponents: .date)
                            .font(BBFont.body)
                            .tint(BBColor.cobalt)
                    }
                }

                ReceiptFormSection("Who paid") {
                    Picker("Paid by", selection: $model.payerID) {
                        ForEach(model.selectableParticipants) { participant in
                            Text(participant.displayName).tag(participant.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(BBColor.cobalt)
                }

                ReceiptFormSection("Split between") {
                    VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 8) {
                            ForEach(model.selectableParticipants) { participant in
                                ParticipantChip(
                                    participant: participant,
                                    isSelected: model.includedIDs.contains(participant.id)
                                ) {
                                    toggle(participant.id, model: model)
                                }
                            }
                        }

                        Picker("Split method", selection: $model.methodChoice) {
                            ForEach(ExpenseFormViewModel.MethodChoice.allCases) { choice in
                                Text(choice.rawValue).tag(choice)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.top, 4)

                        methodInputs(model)
                    }
                }

                ReceiptFormSection("Notes") {
                    HandwrittenTextEditor("Notes", placeholder: "Anything worth remembering…", text: $model.notes)
                }

                if let preview = model.splitPreview {
                    ReceiptFormSection("Each person's share") {
                        VStack(spacing: 4) {
                            ForEach(preview, id: \.name) { line in
                                AmountRow(line.name, amount: line.amount)
                            }
                        }
                    }
                }

                ForEach(model.problems) { problem in
                    errorLine(problem.message)
                }
                if let message = model.saveState.errorMessage {
                    errorLine(message)
                }

                Button {
                    Task {
                        if await model.save() { dismiss() }
                    }
                } label: {
                    if model.saveState.isSaving {
                        ProgressView().tint(BBColor.onCobalt)
                    } else {
                        Text(model.isEditing ? "Save changes" : "Add to ledger")
                    }
                }
                .buttonStyle(.bbPrimaryInverted)
                .disabled(model.saveState.isSaving)
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
    }

    func toggle(_ id: String, model: ExpenseFormViewModel) {
        if model.includedIDs.contains(id) {
            model.includedIDs.remove(id)
        } else {
            model.includedIDs.insert(id)
        }
    }

    @ViewBuilder
    func methodInputs(_ model: ExpenseFormViewModel) -> some View {
        @Bindable var model = model
        let included = model.selectableParticipants.filter { model.includedIDs.contains($0.id) }

        switch model.methodChoice {
        case .equal:
            Text("Split evenly between \(included.count) people. Odd paise are assigned deterministically — nobody pays more than one paisa extra.")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.inkFaded)

        case .payerOnly:
            Text("Personal expense: counts toward the trip total, moves no balances.")
                .font(BBFont.caption)
                .foregroundStyle(BBColor.inkFaded)

        case .exact:
            VStack(spacing: BBLayout.spacingS) {
                ForEach(included) { participant in
                    HStack {
                        Text(participant.displayName)
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.ink)
                        Spacer()
                        TextField("0.00", text: binding(for: participant.id, in: $model.exactTexts))
                            .font(BBFont.amount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .tint(BBColor.cobalt)
                    }
                }
            }

        case .percent:
            VStack(spacing: BBLayout.spacingS) {
                ForEach(included) { participant in
                    HStack {
                        Text(participant.displayName)
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.ink)
                        Spacer()
                        TextField("0", text: binding(for: participant.id, in: $model.percentTexts))
                            .font(BBFont.amount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                            .tint(BBColor.cobalt)
                        Text("%").font(BBFont.body).foregroundStyle(BBColor.inkFaded)
                    }
                }
            }

        case .shares:
            VStack(spacing: BBLayout.spacingS) {
                ForEach(included) { participant in
                    Stepper(value: shareBinding(for: participant.id, model: model), in: 1...20) {
                        HStack {
                            Text(participant.displayName)
                                .font(BBFont.body)
                                .foregroundStyle(BBColor.ink)
                            Spacer()
                            Text("\(model.shareCounts[participant.id] ?? 1) share\((model.shareCounts[participant.id] ?? 1) == 1 ? "" : "s")")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.inkFaded)
                        }
                    }
                    .tint(BBColor.cobalt)
                }
            }
        }
    }

    func binding(for id: String, in dictionary: Binding<[String: String]>) -> Binding<String> {
        Binding(
            get: { dictionary.wrappedValue[id] ?? "" },
            set: { dictionary.wrappedValue[id] = $0 }
        )
    }

    func shareBinding(for id: String, model: ExpenseFormViewModel) -> Binding<Int> {
        Binding(
            get: { model.shareCounts[id] ?? 1 },
            set: { model.shareCounts[id] = $0 }
        )
    }

    func errorLine(_ message: String) -> some View {
        Text(message)
            .font(BBFont.caption)
            .foregroundStyle(BBColor.onCobalt)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(BBColor.stampRed.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusChip))
    }
}

#Preview {
    ExpenseFormView(trip: SeedData.make().trips[0], existing: nil)
        .environment(AppEnvironment.preview())
}
