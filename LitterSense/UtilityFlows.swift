//
//  UtilityFlows.swift
//  LitterSense
//
//  The Reports tab (15) with a real UIGraphicsPDFRenderer export,
//  the History feed (16) and the Reminders screen (17) backed by
//  UNUserNotificationCenter. iOS 14 compatible throughout.
//

import SwiftUI

// MARK: - Reports tab

struct ReportsTabView: View {
    @EnvironmentObject var data: AppData
    @State private var pdfURL: URL?
    @State private var showShare = false
    @State private var toast: String?

    var body: some View {
        NavigationView {
            FormScreen(title: "Reports", displayMode: .large) {
                overviewCard

                if data.zones.isEmpty {
                    EmptyStateView(icon: "doc.text.fill",
                                   title: "Nothing to report yet",
                                   message: "Add zones and assess them — the report fills in as you go.")
                        .padding(.top, 8)
                } else {
                    zoneStateCard
                    AppButton(title: "Export PDF report", icon: "square.and.arrow.up", kind: .primary) { exportPDF() }
                }

                SectionHeader(title: "More", subtitle: "Logs, schedule and spend",
                              icon: "tray.full.fill", accent: AppColor.secondary)
                NavRow("History", subtitle: "\(data.events.count) logged events",
                       icon: "clock.arrow.circlepath", color: AppColor.secondary) { HistoryView() }
                NavRow("Reminders", subtitle: reminderSubtitle,
                       icon: "bell.fill", color: AppColor.primary) { RemindersView() }
                NavRow("Material cost", subtitle: "\(data.currency)\(String(format: "%.0f", data.totalCost)) total",
                       icon: "dollarsign.circle.fill", color: AppColor.primary) { MaterialCostView() }
                NavRow("Foot & egg health", subtitle: "\(data.consequences.count) issues logged",
                       icon: "pawprint.fill", color: AppColor.error) { FootEggHealthView() }
                DisclaimerNote()
            }
            .toast($toast)
            .sheet(isPresented: $showShare) {
                if let url = pdfURL { ShareSheet(items: [url]) }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var reminderSubtitle: String {
        let on = data.reminders.filter { $0.enabled }.count
        return on == 0 ? "None scheduled" : "\(on) active"
    }

    private var overviewCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "Litter health report",
                              subtitle: Fmt.date.string(from: Date()),
                              icon: "doc.text.fill", accent: AppColor.primary)
                RiskMeter(index: data.overallRiskIndex)
                HStack(spacing: 12) {
                    StatPill(title: "Zones", value: "\(data.zones.count)", color: AppColor.primary, icon: "square.grid.2x2.fill")
                    StatPill(title: "Band", value: data.band(for: data.overallRiskIndex).short,
                             color: data.band(for: data.overallRiskIndex).color, icon: "gauge")
                    StatPill(title: "Density", value: String(format: "%.1f/m²", data.density),
                             color: data.density > 5 ? AppColor.error : AppColor.tertiary, icon: "hare.fill")
                }
            }
        }
    }

    private var zoneStateCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Zone states", icon: "list.bullet", accent: AppColor.secondary)
                ForEach(data.zones) { z in
                    let r = data.risk(for: z)
                    HStack(spacing: 10) {
                        Circle().fill(data.band(for: r.index).color).frame(width: 10, height: 10)
                        Text(z.name).font(AppFont.value).foregroundColor(AppColor.textHeading)
                        Spacer()
                        Text(z.moisture.label).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                        Text("\(Int(r.index.rounded()))").font(.system(size: 14, weight: .heavy, design: .monospaced))
                            .foregroundColor(data.band(for: r.index).color)
                    }
                }
            }
        }
    }

    private func exportPDF() {
        var sections: [PDFReportBuilder.Section] = []

        sections.append(PDFReportBuilder.Section(title: "Coop setup", rows: [
            ("Material", data.material.label),
            ("Method", data.method.label),
            ("Floor area", String(format: "%.1f m²", data.floorArea)),
            ("Birds", "\(data.birds)"),
            ("Stocking density", String(format: "%.1f birds/m²", data.density)),
            ("Ventilation", data.ventilation.label),
            ("Overall risk", "\(Int(data.overallRiskIndex.rounded()))/100 · \(data.band(for: data.overallRiskIndex).label)")
        ]))

        for z in data.zones {
            let r = data.risk(for: z)
            let c = data.cycle(for: z)
            sections.append(PDFReportBuilder.Section(title: "Zone · \(z.name)", rows: [
                ("Area", String(format: "%.1f m²", z.area)),
                ("Material", z.material.label),
                ("Moisture", z.moisture.label),
                ("Crust", z.caking.label),
                ("Ammonia smell", z.ammoniaSmell ? "Yes" : "No"),
                ("Risk", "\(Int(r.index.rounded()))/100 · \(data.band(for: r.index).label)"),
                ("Recommended", data.action(for: z).label),
                ("To top-up", Fmt.days(c.daysToTopUp)),
                ("To change", Fmt.days(c.daysToChange))
            ]))
        }

        if !data.costs.isEmpty {
            sections.append(PDFReportBuilder.Section(title: "Material cost", rows: [
                ("Total spend", "\(data.currency)\(String(format: "%.2f", data.totalCost))"),
                ("Entries", "\(data.costs.count)")
            ]))
        }
        if !data.consequences.isEmpty {
            let open = data.consequences.filter { !$0.resolved }.count
            sections.append(PDFReportBuilder.Section(title: "Health issues", rows: [
                ("Logged", "\(data.consequences.count)"),
                ("Open", "\(open)")
            ]))
        }

        if let url = PDFReportBuilder.makeReport(
            title: "LitterSense Report",
            subtitle: Fmt.dateTime.string(from: Date()),
            sections: sections, image: nil) {
            pdfURL = url
            showShare = true
            flashToast($toast, "PDF ready")
        } else {
            Haptics.warning()
            flashToast($toast, "Could not build PDF")
        }
    }
}

// MARK: - 16 History

struct HistoryView: View {
    @EnvironmentObject var data: AppData
    @State private var toast: String?

    var body: some View {
        FormScreen(title: "History") {
            SectionHeader(title: "Care timeline",
                          subtitle: "Assessed, topped-up, turned and changed.",
                          icon: "clock.arrow.circlepath", accent: AppColor.secondary)

            if data.events.isEmpty {
                EmptyStateView(icon: "clock",
                               title: "No history yet",
                               message: "Your assessments and care actions will appear here as a feed.")
                    .padding(.top, 10)
            } else {
                ForEach(data.events) { e in eventRow(e) }
                AppButton(title: "Clear history", icon: "trash", kind: .ghost) {
                    withAnimation { data.events = [] }
                    flashToast($toast, "History cleared")
                }
                .padding(.top, 4)
            }
        }
        .toast($toast)
    }

    private func eventRow(_ e: Assessment) -> some View {
        Card(padding: 12) {
            HStack(spacing: 12) {
                IconBadge(icon: e.kind.icon, color: e.kind.color, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.kind.label).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    if !e.note.isEmpty {
                        Text(e.note).font(AppFont.caption).foregroundColor(AppColor.textSecondary).lineLimit(2)
                    }
                    Text(Fmt.dateTime.string(from: e.date)).font(AppFont.caption).foregroundColor(AppColor.textInactive)
                }
                Spacer()
                if e.kind == .assessed { MoistureBadge(moisture: e.moisture) }
            }
        }
    }
}

// MARK: - 17 Reminders

struct RemindersView: View {
    @EnvironmentObject var data: AppData
    @ObservedObject private var notif = NotificationManager.shared
    @State private var type: ReminderType = .checkDrinkers
    @State private var date = Date().addingTimeInterval(3600)
    @State private var note = ""
    @State private var toast: String?

    var body: some View {
        FormScreen(title: "Reminders") {
            SectionHeader(title: "Stay on the floor's schedule",
                          subtitle: "Real local notifications — no account needed.",
                          icon: "bell.fill", accent: AppColor.primary)

            if !notif.authorized {
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        InfoBanner(text: "Notifications are off. Enable them so reminders actually fire.",
                                   color: AppColor.warn)
                        AppButton(title: "Enable notifications", icon: "bell.fill", kind: .primary) {
                            notif.requestAuthorization { granted in
                                flashToast($toast, granted ? "Notifications on" : "Permission denied")
                            }
                        }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "New reminder", icon: "plus.circle.fill", accent: AppColor.primary)
                    ChipPicker(title: "What", items: ReminderType.allCases, selection: $type,
                               label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                    Text(type.detail).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                    VStack(alignment: .leading, spacing: 6) {
                        FieldLabel("When")
                        DatePicker("", selection: $date, displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(CompactDatePickerStyle())
                            .labelsHidden()
                            .accentColor(AppColor.primary)
                    }
                    AppTextField(title: "Note (optional)", text: $note, placeholder: type.detail, icon: "pencil")
                    AppButton(title: "Schedule reminder", icon: "checkmark", kind: .primary) {
                        var r = Reminder(); r.type = type; r.date = date; r.note = note; r.enabled = true
                        data.addReminder(r)
                        if !notif.authorized {
                            notif.requestAuthorization { granted in
                                if granted { NotificationManager.shared.schedule(r) }
                            }
                        }
                        note = ""
                        flashToast($toast, "Reminder scheduled")
                    }
                }
            }

            SectionHeader(title: "Scheduled", subtitle: "\(data.reminders.count) total",
                          icon: "list.bullet", accent: AppColor.secondary)
            if data.reminders.isEmpty {
                EmptyStateView(icon: "bell.slash",
                               title: "No reminders",
                               message: "Schedule the recurring jobs above so you never miss a damp floor.")
            } else {
                ForEach(data.reminders.sorted(by: { $0.date < $1.date })) { r in reminderRow(r) }
            }
            DisclaimerNote()
        }
        .toast($toast)
        .onAppear { notif.refreshStatus() }
    }

    private func reminderRow(_ r: Reminder) -> some View {
        let isOn = Binding<Bool>(get: { r.enabled }, set: { _ in data.toggleReminder(r) })
        return Card(padding: 12) {
            HStack(spacing: 12) {
                IconBadge(icon: r.type.icon, color: r.enabled ? AppColor.primary : AppColor.textInactive, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.type.label).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    Text(Fmt.dateTime.string(from: r.date)).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                    if !r.note.isEmpty {
                        Text(r.note).font(AppFont.caption).foregroundColor(AppColor.textInactive).lineLimit(1)
                    }
                }
                Spacer()
                Toggle("", isOn: isOn).labelsHidden().toggleStyle(SwitchToggleStyle(tint: AppColor.primary))
            }
            .contextMenu {
                Button(action: { withAnimation { data.deleteReminder(r) } }) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}
