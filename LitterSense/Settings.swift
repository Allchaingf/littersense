//
//  Settings.swift
//  LitterSense
//
//  The Settings tab (18). Every control is wired to AppData and has a
//  real, visible effect: theme recolors the whole app, setup drives the
//  risk engine, the threshold sliders re-band risk everywhere via
//  `band(for:)`, units change every measurement, and notifications call
//  UNUserNotificationCenter for real. iOS 14 compatible.
//

import SwiftUI

// MARK: - User-tunable risk banding

extension AppData {
    /// Classify a 0…100 risk index using the user's own thresholds.
    /// Used across Reports / Care so moving the sliders is visible everywhere.
    func band(for index: Double) -> RiskLevel {
        if index >= dangerThreshold { return .danger }
        if index >= attentionThreshold { return .attention }
        return .ok
    }
}

// MARK: - Settings tab

struct SettingsTabView: View {
    @EnvironmentObject var data: AppData
    @ObservedObject private var notif = NotificationManager.shared

    @State private var showBackup = false
    @State private var showResetAlert = false
    @State private var toast: String?

    private let currencies = ["$", "€", "£", "₽", "¥", "kr"]

    var body: some View {
        NavigationView {
            FormScreen(title: "Settings", displayMode: .large) {
                appearanceCard
                setupCard
                thresholdCard
                unitsCard
                notificationsCard
                dataCard
                aboutCard
            }
            .toast($toast)
            .sheet(isPresented: $showBackup) { BackupView().environmentObject(data) }
            .alert(isPresented: $showResetAlert) {
                Alert(title: Text("Reset everything?"),
                      message: Text("This deletes all zones, photos, logs and reminders. This can't be undone."),
                      primaryButton: .destructive(Text("Reset")) {
                          data.resetAll()
                          flashToast($toast, "Everything reset")
                      },
                      secondaryButton: .cancel())
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    // MARK: Appearance

    private var appearanceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Appearance", subtitle: "Recolors the whole app instantly",
                              icon: "paintbrush.fill", accent: AppColor.primary)
                ChipPicker(title: "Theme", items: ThemeMode.allCases, selection: $data.themeMode,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                InfoBanner(text: "Dark keeps the warm-litter look; Light is a cream companion; System follows your device.",
                           color: AppColor.primary, icon: "circle.lefthalf.fill")
            }
        }
    }

    // MARK: Setup (drives the engine)

    private var setupCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Coop setup", subtitle: "Feeds the ammonia-risk engine",
                              icon: "square.grid.3x3.fill", accent: AppColor.secondary)
                ChipPicker(title: "Default material", items: LitterMaterial.allCases, selection: $data.material,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                ChipPicker(title: "Method", items: LitterMethod.allCases, selection: $data.method,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.secondary)
                ChipPicker(title: "Ventilation", items: Ventilation.allCases, selection: $data.ventilation,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.tertiary)
                NumberField(title: "Floor area", value: areaBinding($data.floorArea, data.unitSystem),
                            suffix: data.unitSystem.areaSuffix, icon: "square.dashed")
                CounterRow(title: "Birds", subtitle: "Flock size on this floor",
                           icon: "hare.fill", value: $data.birds, range: 1...500, accent: AppColor.secondary)
                ValueRow(label: "Stocking density",
                         value: String(format: "%.1f birds/m²", data.density),
                         color: data.density > 5 ? AppColor.error : AppColor.tertiary, strong: true)
            }
        }
    }

    // MARK: Risk thresholds

    private var thresholdCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Risk banding", subtitle: "Where Attention and Danger begin",
                              icon: "gauge", accent: AppColor.warn)
                AppSlider(title: "Attention from", value: $data.attentionThreshold,
                          range: 10...60, step: 1, suffix: "/100", accent: AppColor.warn)
                AppSlider(title: "Danger from", value: $data.dangerThreshold,
                          range: 40...95, step: 1, suffix: "/100", accent: AppColor.error)
                // Keep danger above attention so the bands stay sensible.
                Color.clear.frame(height: 0)
                    .onChange(of: data.attentionThreshold) { v in
                        if data.dangerThreshold <= v { data.dangerThreshold = min(95, v + 5) }
                    }
                    .onChange(of: data.dangerThreshold) { v in
                        if data.attentionThreshold >= v { data.attentionThreshold = max(10, v - 5) }
                    }
                let band = data.band(for: data.overallRiskIndex)
                ValueRow(label: "Current overall \(Int(data.overallRiskIndex.rounded()))/100",
                         value: band.label, color: band.color, strong: true)
            }
        }
    }

    // MARK: Units & currency

    private var unitsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Units & money", subtitle: "Applies to every measurement",
                              icon: "ruler.fill", accent: AppColor.primary)
                ChipPicker(title: "Units", items: UnitSystem.allCases, selection: $data.unitSystem,
                           label: { $0.label }, accent: AppColor.primary)
                FieldLabel("Currency")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        ForEach(currencies, id: \.self) { sym in currencyChip(sym) }
                    }.padding(.vertical, 2)
                }
                NumberField(title: "Default cost / bag", value: $data.costPerBag,
                            suffix: data.currency, icon: "tag.fill")
            }
        }
    }

    private func currencyChip(_ sym: String) -> some View {
        let isSel = data.currency == sym
        return Button(action: {
            Haptics.tap()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { data.currency = sym }
        }) {
            Text(sym)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(isSel ? .white : AppColor.textBody)
                .frame(width: 46, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSel ? AppColor.primary : AppColor.backgroundAlt))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSel ? AppColor.primary : AppColor.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: Notifications

    private var notificationsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Notifications", subtitle: notif.authorized ? "Allowed" : "Not yet allowed",
                              icon: "bell.fill", accent: AppColor.primary)
                AppToggleRow(title: "Enable reminders", subtitle: "Schedule real local notifications",
                             icon: "bell.fill", isOn: $data.notificationsEnabled, accent: AppColor.primary)
                    .onChange(of: data.notificationsEnabled) { on in
                        if on {
                            notif.requestAuthorization { granted in
                                if granted {
                                    for r in data.reminders where r.enabled { NotificationManager.shared.schedule(r) }
                                }
                            }
                        } else {
                            NotificationManager.shared.cancelAll()
                        }
                    }
                NavRow("Manage reminders", subtitle: "\(data.reminders.filter { $0.enabled }.count) active",
                       icon: "list.bullet", color: AppColor.primary) { RemindersView() }
            }
        }
    }

    // MARK: Data

    private var dataCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Data", subtitle: "Local-only — nothing leaves the device",
                              icon: "internaldrive.fill", accent: AppColor.secondary)
                AppButton(title: "Backup / Export JSON", icon: "square.and.arrow.up", kind: .secondary) {
                    showBackup = true
                }
                AppButton(title: "Load sample data", icon: "square.grid.2x2.fill", kind: .ghost) {
                    data.loadSampleData(); flashToast($toast, "Sample loaded")
                }
                AppButton(title: "Reset everything", icon: "trash", kind: .danger) {
                    showResetAlert = true
                }
            }
        }
    }

    private var aboutCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "About", icon: "info.circle.fill", accent: AppColor.primary)
                ValueRow(label: "App", value: "LitterSense", color: AppColor.textBody)
                ValueRow(label: "Version", value: "1.0", color: AppColor.textBody)
                Text("LitterSense scores ammonia & caking risk from moisture, stocking density and ventilation, runs the deep-litter cycle and keeps your coop floor healthy.")
                    .font(AppFont.body(13)).foregroundColor(AppColor.textSecondary)
                DisclaimerNote()
            }
        }
    }
}

// MARK: - Backup sheet

struct BackupView: View {
    @EnvironmentObject var data: AppData
    @Environment(\.presentationMode) private var presentationMode
    @State private var showShare = false

    var body: some View {
        NavigationView {
            ZStack {
                ScreenBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        InfoBanner(text: "This is your full data as JSON. Share it to keep a backup, or copy it somewhere safe.",
                                   color: AppColor.primary, icon: "doc.on.doc.fill")
                        AppButton(title: "Share backup", icon: "square.and.arrow.up", kind: .primary) {
                            showShare = true
                        }
                        Card {
                            Text(data.exportJSON())
                                .font(.system(size: 11, weight: .regular, design: .monospaced))
                                .foregroundColor(AppColor.textBody)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationBarTitle("Backup", displayMode: .inline)
            .navigationBarItems(trailing: Button("Done") { presentationMode.wrappedValue.dismiss() })
            .sheet(isPresented: $showShare) { ShareSheet(items: [data.exportJSON()]) }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }
}
