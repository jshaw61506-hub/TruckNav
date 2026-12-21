import SwiftUI
import TruckRules

/// Truck profile, safety buffer and route options. Big steppers only, no
/// keyboard, and the whole screen locks while the truck is moving.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section {
                    InchStepper(title: "Height", length: $settings.truck.height, range: 120...168)
                    InchStepper(title: "Safety buffer", length: $settings.truck.heightBuffer, range: 0...12,
                                format: { "+\(Int($0.totalInches.rounded())) in" })
                    LabeledContent("Height used for bridges") {
                        Text(settings.truck.workingHeight.description).bold()
                    }
                } header: {
                    Text("Height")
                } footer: {
                    Text("Every bridge is checked against your height plus the buffer.")
                }

                Section("Size") {
                    InchStepper(title: "Width", length: $settings.truck.width, range: 96...120)
                    InchStepper(title: "Overall length", length: $settings.truck.length, range: 240...1200, step: 12)
                }

                Section {
                    ForEach($settings.truck.axleGroups, id: \.name) { $group in
                        Stepper(value: Binding(
                            get: { group.weight.pounds.rounded() },
                            set: { group.weight = .pounds($0) }
                        ), in: 1_000...60_000, step: 500) {
                            LabeledContent(group.name + " (\(group.axleCount) axle\(group.axleCount == 1 ? "" : "s"))") {
                                Text(Self.pounds(group.weight)).monospacedDigit()
                            }
                        }
                    }
                    LabeledContent("Gross weight") {
                        Text(Self.pounds(settings.truck.grossWeight)).bold().monospacedDigit()
                    }
                } header: {
                    Text("Weight")
                } footer: {
                    Text("Set these to your heaviest load. Roads with lower weight or per-axle limits are avoided.")
                }

                Section {
                    Toggle("Hazmat load", isOn: $settings.truck.hazmat)
                } footer: {
                    Text("When on, roads and tunnels closed to hazardous materials are avoided.")
                }

                Section("Avoid") {
                    Toggle("Toll roads", isOn: $settings.avoid.tolls)
                    Toggle("Ferries", isOn: $settings.avoid.ferries)
                    Toggle("Unpaved roads", isOn: $settings.avoid.unpaved)
                }

                Section {
                    Toggle("Frost laws in effect", isOn: $settings.frostLawsActive)
                } header: {
                    Text("Michigan seasonal limits")
                } footer: {
                    Text("Turn on when MDOT or your county road commission announces seasonal weight restrictions. Restricted roads are avoided and the speed limit on them drops to 35 mph.")
                }

                Section {
                    Button("Reset truck to 13'6\" semi defaults", role: .destructive) {
                        settings.resetTruckToDefault()
                    }
                    .frame(minHeight: 44)
                }
            }
            .controlSize(.large)
            .navigationTitle("Truck & Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.font(.headline)
                }
            }
            .lockedWhileMoving()
        }
    }

    static func pounds(_ mass: Mass) -> String {
        "\(Int(mass.pounds.rounded()).formatted()) lb"
    }
}

/// Stepper over a length in whole inches, shown as feet and inches.
private struct InchStepper: View {
    var title: String
    @Binding var length: Length
    var range: ClosedRange<Double>
    var step: Double = 1
    var format: (Length) -> String = { $0.description }

    var body: some View {
        Stepper(value: Binding(
            get: { length.totalInches.rounded() },
            set: { length = .inches($0) }
        ), in: range, step: step) {
            LabeledContent(title) {
                Text(format(length)).monospacedDigit()
            }
        }
    }
}
