//
//  LitterBoardFlows.swift
//  LitterSense
//
//  The "Board" tab (zone grid + overall risk + action of the day) plus
//  Add Zone, Litter Assessment, Ammonia Risk breakdown, and Zone Detail.
//  Also the "Cycle" tab (deep-litter cycle, top-up calc, turn & aerate).
//
//  All views read/write the live store through `data.binding(zoneID)`
//  so edits autosave.
//

import SwiftUI

// MARK: - Unit-aware binding helpers

func areaBinding(_ b: Binding<Double>, _ us: UnitSystem) -> Binding<Double> {
    Binding(get: { us.area(fromMetric: b.wrappedValue) },
            set: { b.wrappedValue = us.areaToMetric($0) })
}
func depthBinding(_ b: Binding<Double>, _ us: UnitSystem) -> Binding<Double> {
    Binding(get: { us.depth(fromMetric: b.wrappedValue) },
            set: { b.wrappedValue = us.depthToMetric($0) })
}

// MARK: - Reusable zone summary card

struct ZoneRiskRow: View {
    let zone: Zone
    @EnvironmentObject var data: AppData

    var body: some View {
        let r = data.risk(for: zone)
        return Card {
            HStack(spacing: 13) {
                IconBadge(icon: zone.material.icon, color: r.level.color, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(zone.name).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading).lineLimit(1)
                    HStack(spacing: 7) {
                        MoistureBadge(moisture: zone.moisture)
                        Text("\(Int(r.index.rounded()))/100")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(r.level.color)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    RiskBadge(level: r.level)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.textInactive)
                }
            }
        }
    }
}

// MARK: - BOARD TAB (Screen 01)

struct LitterBoardTabView: View {
    @EnvironmentObject var data: AppData
    @State private var goNewZone = false
    @State private var newZoneID: UUID?
    @State private var toast: String?

    var body: some View {
        NavigationView {
            FormScreen(title: "Litter Board", displayMode: .large) {
                overviewCard

                HStack(spacing: 12) {
                    AppButton(title: "Add Zone", icon: "plus", kind: .signal) { createZone() }
                    AppButton(title: "Sample", icon: "square.grid.2x2.fill", kind: .secondary, fill: false) {
                        data.loadSampleData(); flashToast($toast, "Sample loaded")
                    }
                }

                if data.zones.isEmpty {
                    EmptyStateView(icon: "square.grid.2x2.fill",
                                   title: "No zones yet",
                                   message: "Add a floor zone (e.g. by the drinkers) to start scoring litter health.")
                    .padding(.top, 16)
                } else {
                    actionAndWorstCard

                    SectionHeader(title: "Floor zones", subtitle: "\(data.zones.count) tracked · tap to open",
                                  icon: "square.grid.2x2.fill", accent: AppColor.primary)
                    ForEach(data.zones) { zone in
                        NavigationLink(destination: ZoneDetailView(zoneID: zone.id)) {
                            ZoneRiskRow(zone: zone)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .contextMenu {
                            Button(action: { data.selectedZoneID = zone.id }) {
                                Label("Make active", systemImage: "checkmark")
                            }
                            Button(action: { withAnimation { data.delete(zone) } }) {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }

                    NavRow("Ammonia Risk breakdown", subtitle: "What is pushing the score up",
                           icon: "exclamationmark.triangle.fill", color: AppColor.error) {
                        AmmoniaRiskView()
                    }
                    DisclaimerNote()
                }

                navLink
            }
            .toast($toast)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var navLink: some View {
        Group {
            if let id = newZoneID {
                NavigationLink(destination: AssessmentView(zoneID: id), isActive: $goNewZone) {
                    EmptyView()
                }
            }
        }
    }

    private func createZone() {
        var z = Zone()
        z.name = "Zone \(data.zones.count + 1)"
        z.material = data.material
        z.layerDepth = data.material.fullLayerDepth
        let added = data.addZone(z)
        newZoneID = added.id
        DispatchQueue.main.async { goNewZone = true }
    }

    private var overviewCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionHeader(title: "Coop overview",
                                  subtitle: "\(data.method.label) · \(data.material.label)",
                                  icon: "square.grid.3x3.fill", accent: AppColor.primary)
                    Spacer()
                    Image(systemName: data.overallRiskLevel.icon)
                        .foregroundColor(data.overallRiskLevel.color)
                        .font(.system(size: 22, weight: .bold))
                }
                RiskMeter(index: data.overallRiskIndex)
                HStack(spacing: 12) {
                    StatPill(title: "Zones", value: "\(data.zones.count)", color: AppColor.primary, icon: "square.grid.2x2.fill")
                    StatPill(title: "Density", value: String(format: "%.1f/m²", data.density),
                             color: data.density > 5 ? AppColor.error : AppColor.tertiary, icon: "hare.fill")
                    StatPill(title: "Vent", value: data.ventilation.label,
                             color: data.ventilation == .poor ? AppColor.error : AppColor.tertiary, icon: "wind")
                }
            }
        }
    }

    private var actionAndWorstCard: some View {
        let action = data.actionOfTheDay
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Action of the day", subtitle: action.detail,
                              icon: action.icon, accent: action.color)
                if let worst = data.worstZone {
                    let c = data.cycle(for: worst)
                    HStack(spacing: 12) {
                        StatPill(title: "Worst zone", value: worst.name, color: data.risk(for: worst).level.color,
                                 icon: "exclamationmark.triangle.fill")
                        StatPill(title: "To top-up", value: Fmt.days(c.daysToTopUp),
                                 color: c.daysToTopUp < 0 ? AppColor.error : AppColor.primary, icon: "plus")
                        StatPill(title: "To change", value: Fmt.days(c.daysToChange),
                                 color: c.daysToChange < 0 ? AppColor.error : AppColor.secondary, icon: "arrow.triangle.2.circlepath")
                    }
                    NavigationLink(destination: actionDestination(action, zone: worst)) {
                        HStack {
                            Image(systemName: action.icon).font(.system(size: 15, weight: .bold))
                            Text("Do it: \(action.label)").font(.system(size: 16, weight: .bold, design: .rounded))
                            Spacer()
                            Image(systemName: "arrow.right").font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.vertical, 13).padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(action.color))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    @ViewBuilder
    private func actionDestination(_ action: LitterAction, zone: Zone) -> some View {
        switch action {
        case .topUp: TopUpCalcView(zoneID: zone.id)
        case .turnFluff: TurnAerateView(zoneID: zone.id)
        case .ventilate: VentilationLinkView()
        case .fullChange: DeepLitterCycleView(zoneID: zone.id)
        }
    }
}

// MARK: - 02 Add Zone

struct AddZoneView: View {
    @EnvironmentObject var data: AppData
    @Environment(\.presentationMode) private var presentationMode
    @State private var name = ""
    @State private var preset: ZonePreset = .byDrinkers
    @State private var area: Double = 2.0
    @State private var material: LitterMaterial = .woodShavings
    @State private var toast: String?

    var body: some View {
        FormScreen(title: "Add Zone") {
            SectionHeader(title: "New floor zone", subtitle: "Name it and set its litter.",
                          icon: "plus.square.fill", accent: AppColor.signal)
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    FieldLabel("Preset")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 9) {
                            ForEach(ZonePreset.allCases) { p in
                                presetChip(p)
                            }
                        }.padding(.vertical, 2)
                    }
                    AppTextField(title: "Name", text: $name, placeholder: preset.label, icon: "pencil")
                    NumberField(title: "Area", value: areaBinding($area, data.unitSystem),
                                suffix: data.unitSystem.areaSuffix, icon: "square.dashed")
                    ChipPicker(title: "Material", items: LitterMaterial.allCases, selection: $material,
                               label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                    InfoBanner(text: material.careNote, color: AppColor.primary, icon: material.icon)
                }
            }
            AppButton(title: "Save Zone", icon: "checkmark", kind: .primary) { save() }
            DisclaimerNote()
        }
        .toast($toast)
        .onAppear { material = data.material }
    }

    private func presetChip(_ p: ZonePreset) -> some View {
        let isSel = p == preset
        return Button(action: {
            Haptics.tap()
            withAnimation { preset = p; if name.isEmpty { name = p.label } }
        }) {
            HStack(spacing: 6) {
                Image(systemName: p.icon).font(.system(size: 13, weight: .bold))
                Text(p.label).font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundColor(isSel ? .white : AppColor.textBody)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(isSel ? AppColor.signal : AppColor.backgroundAlt))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(isSel ? AppColor.signal : AppColor.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func save() {
        var z = Zone()
        z.name = name.isEmpty ? preset.label : name
        z.area = area
        z.material = material
        z.layerDepth = material.fullLayerDepth
        data.addZone(z)
        Haptics.success()
        presentationMode.wrappedValue.dismiss()
    }
}

// MARK: - 03 Litter Assessment

struct AssessmentView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var toast: String?
    @State private var showPicker = false
    @State private var pendingPhoto: String?

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: "Assess Litter") { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
        .sheet(isPresented: $showPicker) {
            ImagePicker { image in
                if let name = PhotoStore.save(image) { pendingPhoto = name }
            }
        }
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let r = data.risk(for: zone.wrappedValue)
        SectionHeader(title: zone.wrappedValue.name,
                      subtitle: "Quick-enter how the litter looks and smells.",
                      icon: "drop.fill", accent: AppColor.primary)

        Card {
            VStack(alignment: .leading, spacing: 14) {
                ChipPicker(title: "Moisture", items: Moisture.allCases, selection: zone.moisture,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                ChipPicker(title: "Crust / caking", items: Caking.allCases, selection: zone.caking,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.secondary)
                AppToggleRow(title: "Ammonia smell?", subtitle: "Sharp, eye-watering odour",
                             icon: "wind", isOn: zone.ammoniaSmell, accent: AppColor.error)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                RiskMeter(index: r.index)
                ValueRow(label: "Recommended", value: data.action(for: zone.wrappedValue).label,
                         color: data.action(for: zone.wrappedValue).color, strong: true)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                FieldLabel("Optional photo")
                if let p = pendingPhoto { PhotoThumb(file: p, height: 150) }
                AppButton(title: pendingPhoto == nil ? "Add Photo" : "Replace Photo",
                          icon: "camera.fill", kind: .ghost) { showPicker = true }
            }
        }

        AppButton(title: "Save Assessment", icon: "checkmark", kind: .primary) {
            save(zone)
        }
        DisclaimerNote()
    }

    private func save(_ zone: Binding<Zone>) {
        data.appendZoneHistory(zoneID, kind: .assessed, photoFile: pendingPhoto)
        data.logEvent(.assessed, zone: zone.wrappedValue)
        pendingPhoto = nil
        flashToast($toast, "Assessment saved")
    }
}

// MARK: - 04 Ammonia Risk

struct AmmoniaRiskView: View {
    @EnvironmentObject var data: AppData

    var body: some View {
        FormScreen(title: "Ammonia Risk") {
            if let worst = data.worstZone {
                content(worst)
            } else {
                EmptyStateView(icon: "exclamationmark.triangle",
                               title: "No zones to score",
                               message: "Add a zone and assess it to compute ammonia risk.")
                .padding(.top, 50)
            }
        }
    }

    @ViewBuilder
    private func content(_ zone: Zone) -> some View {
        let r = data.risk(for: zone)
        SectionHeader(title: "Live ammonia / caking risk",
                      subtitle: "Worst zone: \(zone.name)",
                      icon: "exclamationmark.triangle.fill", accent: r.level.color)

        Card { RiskMeter(index: r.index) }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "How it is built", icon: "function", accent: AppColor.primary)
                ValueRow(label: "Moisture severity", value: String(format: "%.0f%%", r.moistureSeverity * 100),
                         color: AppColor.signal, strong: true)
                ValueRow(label: "× Stocking density", value: String(format: "× %.2f", r.densityFactor),
                         color: AppColor.primary)
                ValueRow(label: "× Ventilation", value: String(format: "× %.1f", r.ventMultiplier),
                         color: data.ventilation == .poor ? AppColor.error : AppColor.tertiary)
                ValueRow(label: "× Material (absorbency)", value: String(format: "× %.2f", r.absorbencyFactor),
                         color: AppColor.secondary)
                Divider().background(AppColor.divider)
                ValueRow(label: "+ Care recency penalty", value: String(format: "+%.0f", r.recencyPenalty * 20),
                         color: AppColor.warn)
                ValueRow(label: "Risk index", value: "\(Int(r.index.rounded())) / 100",
                         color: r.level.color, strong: true)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "What raises it", icon: "arrow.up.circle.fill", accent: AppColor.error)
                ForEach(r.drivers, id: \.self) { d in
                    HStack(alignment: .top, spacing: 9) {
                        Image(systemName: "circle.fill").font(.system(size: 6)).foregroundColor(AppColor.signal)
                            .padding(.top, 6)
                        Text(d).font(AppFont.body(14)).foregroundColor(AppColor.textBody)
                        Spacer(minLength: 0)
                    }
                }
            }
        }

        if !r.consequences.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "If left unchecked", icon: "heart.slash.fill", accent: AppColor.error)
                    ForEach(r.consequences, id: \.self) { c in
                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 12))
                                .foregroundColor(AppColor.error).padding(.top, 2)
                            Text(c).font(AppFont.body(14)).foregroundColor(AppColor.textBody)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }

        VStack(spacing: 10) {
            LinkButton("Open recommended action", icon: data.actionOfTheDay.icon, kind: .signal) {
                actionDest(zone)
            }
            LinkButton("Ventilation guidance", icon: "wind", kind: .tertiary) { VentilationLinkView() }
        }
        DisclaimerNote()
    }

    @ViewBuilder
    private func actionDest(_ zone: Zone) -> some View {
        switch data.action(for: zone) {
        case .topUp: TopUpCalcView(zoneID: zone.id)
        case .turnFluff: TurnAerateView(zoneID: zone.id)
        case .ventilate: VentilationLinkView()
        case .fullChange: DeepLitterCycleView(zoneID: zone.id)
        }
    }
}

// MARK: - 13 Zone Detail

struct ZoneDetailView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var toast: String?

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: zone.wrappedValue.name) { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let r = data.risk(for: zone.wrappedValue)
        let c = data.cycle(for: zone.wrappedValue)

        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    IconBadge(icon: zone.wrappedValue.material.icon, color: r.level.color, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(zone.wrappedValue.name).font(AppFont.sectionTitle).foregroundColor(AppColor.textHeading)
                        HStack(spacing: 6) {
                            RiskBadge(level: r.level)
                            MoistureBadge(moisture: zone.wrappedValue.moisture)
                        }
                    }
                    Spacer()
                }
                RiskMeter(index: r.index)
                HStack(spacing: 12) {
                    StatPill(title: "Area", value: String(format: "%.1f %@", data.unitSystem.area(fromMetric: zone.wrappedValue.area), data.unitSystem.areaSuffix),
                             color: AppColor.primary, icon: "square.dashed")
                    StatPill(title: "Material", value: zone.wrappedValue.material.label,
                             color: AppColor.secondary, icon: zone.wrappedValue.material.icon)
                }
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Cycle status", subtitle: data.method.label,
                              icon: "arrow.triangle.2.circlepath", accent: AppColor.secondary)
                ValueRow(label: "Last top-up", value: Fmt.relative(zone.wrappedValue.lastTopUp), color: AppColor.primary)
                ValueRow(label: "Last turn", value: Fmt.relative(zone.wrappedValue.lastTurn), color: AppColor.secondary)
                ValueRow(label: "Bed age", value: "\(c.bedAgeDays) days", color: AppColor.textBody)
                ValueRow(label: "To full change", value: Fmt.days(c.daysToChange),
                         color: c.daysToChange < 0 ? AppColor.error : AppColor.tertiary, strong: true)
            }
        }

        SectionHeader(title: "Actions", icon: "bolt.fill", accent: AppColor.signal)
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                AppButton(title: "Top up", icon: "plus", kind: .primary) {
                    data.recordTopUp(zoneID: zoneID); flashToast($toast, "Topped up")
                }
                AppButton(title: "Turn", icon: "arrow.up.arrow.down", kind: .secondary) {
                    data.recordTurn(zoneID: zoneID); flashToast($toast, "Turned & fluffed")
                }
            }
            AppButton(title: "Full change", icon: "arrow.triangle.2.circlepath", kind: .danger) {
                data.recordChange(zoneID: zoneID); flashToast($toast, "Litter changed")
            }
        }

        SectionHeader(title: "Open", icon: "list.bullet", accent: AppColor.primary)
        VStack(spacing: 10) {
            NavRow("Assess litter", subtitle: "Moisture, crust, smell", icon: "drop.fill", color: AppColor.primary) {
                AssessmentView(zoneID: zoneID)
            }
            NavRow("Deep-litter cycle", subtitle: "Depth, top-up, turn, maturing", icon: "square.stack.3d.up.fill", color: AppColor.secondary) {
                DeepLitterCycleView(zoneID: zoneID)
            }
            NavRow("Top-up calculator", subtitle: "Dry material volume needed", icon: "cube.box.fill", color: AppColor.primary) {
                TopUpCalcView(zoneID: zoneID)
            }
            NavRow("Marker photos", subtitle: "Before / after this zone", icon: "photo", color: AppColor.tertiary) {
                MarkerPhotoView(zoneID: zoneID)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                AppTextField(title: "Name", text: zone.name, placeholder: "Zone name", icon: "pencil")
                ChipPicker(title: "Material", items: LitterMaterial.allCases, selection: zone.material,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel("Notes")
                    TextEditor(text: zone.notes)
                        .frame(height: 70).font(AppFont.value).foregroundColor(AppColor.textBody)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(AppColor.backgroundAlt))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColor.border, lineWidth: 1))
                }
            }
        }

        if !zone.wrappedValue.history.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Zone history", subtitle: "\(zone.wrappedValue.history.count) events",
                                  icon: "clock.fill", accent: AppColor.primary)
                    ForEach(zone.wrappedValue.history.prefix(8)) { a in
                        HStack(spacing: 10) {
                            IconBadge(icon: a.kind.icon, color: a.kind.color, size: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.kind.label).font(AppFont.value).foregroundColor(AppColor.textHeading)
                                Text("\(a.moisture.label) · \(Fmt.relative(a.date))")
                                    .font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                            }
                            Spacer()
                            if a.photoFile != nil {
                                Image(systemName: "photo").font(.system(size: 12)).foregroundColor(AppColor.tertiary)
                            }
                        }
                    }
                }
            }
        }

        AppButton(title: "Delete zone", icon: "trash", kind: .danger, fill: false) {
            data.delete(zone.wrappedValue)
        }
        DisclaimerNote()
    }
}

// MARK: - CYCLE TAB

struct CycleTabView: View {
    @EnvironmentObject var data: AppData

    var body: some View {
        NavigationView {
            Group {
                if data.zones.isEmpty {
                    NoZoneView { addQuickZone() }
                } else {
                    let id = data.selectedZoneID ?? data.zones.first!.id
                    FormScreen(title: "Deep Litter", displayMode: .large) {
                        ZoneSelector()
                        if let zone = data.binding(id) {
                            cycleSummary(zone.wrappedValue)
                            SectionHeader(title: "Cycle tools", subtitle: "Maintain the deep-litter bed",
                                          icon: "arrow.triangle.2.circlepath", accent: AppColor.secondary)
                            VStack(spacing: 10) {
                                NavRow("Deep-litter cycle", subtitle: "Depth, maturing, refresh gate",
                                       icon: "square.stack.3d.up.fill", color: AppColor.secondary) {
                                    DeepLitterCycleView(zoneID: id)
                                }
                                NavRow("Top-up calculator", subtitle: "Dry volume + bags",
                                       icon: "cube.box.fill", color: AppColor.primary) {
                                    TopUpCalcView(zoneID: id)
                                }
                                NavRow("Turn & aerate", subtitle: "Break the crust, log a turn",
                                       icon: "arrow.up.arrow.down", color: AppColor.secondary) {
                                    TurnAerateView(zoneID: id)
                                }
                                NavRow("Wet spot fix", subtitle: "Local damp under drinkers / leaks",
                                       icon: "drop.triangle.fill", color: AppColor.signal) {
                                    WetSpotFixView(zoneID: id)
                                }
                            }
                            DisclaimerNote()
                        }
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func cycleSummary(_ zone: Zone) -> some View {
        let c = data.cycle(for: zone)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: zone.name, subtitle: "\(data.method.label) cycle",
                              icon: "square.stack.3d.up.fill", accent: AppColor.secondary)
                MaturityBar(fraction: c.maturityFraction)
                HStack(spacing: 12) {
                    StatPill(title: "Top-up", value: Fmt.days(c.daysToTopUp),
                             color: c.daysToTopUp < 0 ? AppColor.error : AppColor.primary, icon: "plus")
                    StatPill(title: "Turn", value: Fmt.days(c.daysToTurn),
                             color: c.daysToTurn < 0 ? AppColor.error : AppColor.secondary, icon: "arrow.up.arrow.down")
                    StatPill(title: "Change", value: Fmt.days(c.daysToChange),
                             color: c.daysToChange < 0 ? AppColor.error : AppColor.tertiary, icon: "arrow.triangle.2.circlepath")
                }
            }
        }
    }

    private func addQuickZone() {
        var z = Zone()
        z.name = "Zone \(data.zones.count + 1)"
        z.material = data.material
        data.addZone(z)
    }
}

struct MaturityBar: View {
    var fraction: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                FieldLabel("Lower-layer maturing")
                Spacer()
                Text("\(Int(fraction * 100))%").font(AppFont.value).foregroundColor(AppColor.tertiary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.backgroundDeep)
                    Capsule().fill(AppGradient.tertiary).frame(width: geo.size.width * CGFloat(min(1, max(0.02, fraction))))
                }
            }
            .frame(height: 14)
        }
    }
}

// MARK: - 05 Deep Litter Cycle

struct DeepLitterCycleView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var toast: String?

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: "Deep Litter Cycle") { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let c = data.cycle(for: zone.wrappedValue)
        let needsRefresh = c.daysToChange <= 0
        SectionHeader(title: "Manage the bed",
                      subtitle: "Build layers, turn to compost, refresh when due.",
                      icon: "square.stack.3d.up.fill", accent: AppColor.secondary)

        Card {
            VStack(alignment: .leading, spacing: 12) {
                AppSlider(title: "Current layer depth",
                          value: depthBinding(zone.layerDepth, data.unitSystem),
                          range: data.unitSystem == .metric ? 2...30 : 1...12, step: 1,
                          suffix: data.unitSystem.depthSuffix, accent: AppColor.secondary)
                LayerDepthView(depthM: zone.wrappedValue.layerDepth, fullM: zone.wrappedValue.material.fullLayerDepth)
                ValueRow(label: "Recommended full depth",
                         value: String(format: "%.0f %@", data.unitSystem.depth(fromMetric: zone.wrappedValue.material.fullLayerDepth), data.unitSystem.depthSuffix),
                         color: AppColor.primary, strong: true)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Cycle dates", icon: "calendar", accent: AppColor.primary)
                ValueRow(label: "Bed started", value: Fmt.relative(zone.wrappedValue.bedStarted))
                ValueRow(label: "Last top-up", value: Fmt.relative(zone.wrappedValue.lastTopUp), color: AppColor.primary)
                ValueRow(label: "Last turn", value: Fmt.relative(zone.wrappedValue.lastTurn), color: AppColor.secondary)
                ValueRow(label: "Last full change", value: Fmt.relative(zone.wrappedValue.lastChange), color: AppColor.tertiary)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                MaturityBar(fraction: c.maturityFraction)
                if needsRefresh {
                    InfoBanner(text: "Refresh gate open — the bed is past its change interval. Do a full change.",
                               color: AppColor.error, icon: "exclamationmark.triangle.fill")
                } else {
                    InfoBanner(text: "Bed is within its cycle. Keep topping up and turning; full change \(Fmt.days(c.daysToChange)).",
                               color: AppColor.tertiary, icon: "checkmark.circle.fill")
                }
            }
        }

        SectionHeader(title: "Log", icon: "square.and.pencil", accent: AppColor.signal)
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                AppButton(title: "Log top-up", icon: "plus", kind: .primary) {
                    data.recordTopUp(zoneID: zoneID); flashToast($toast, "Top-up logged")
                }
                AppButton(title: "Log turn", icon: "arrow.up.arrow.down", kind: .secondary) {
                    data.recordTurn(zoneID: zoneID); flashToast($toast, "Turn logged")
                }
            }
            AppButton(title: "Log full change (resets timers)", icon: "arrow.triangle.2.circlepath", kind: .danger) {
                data.recordChange(zoneID: zoneID); flashToast($toast, "Full change logged")
            }
            LinkButton("Top-up calculator", icon: "cube.box.fill", kind: .ghost) { TopUpCalcView(zoneID: zoneID) }
        }
        DisclaimerNote()
    }
}

struct LayerDepthView: View {
    var depthM: Double
    var fullM: Double
    var body: some View {
        let frac = min(1, max(0.05, depthM / max(0.01, fullM)))
        return GeometryReader { geo in
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 10).fill(AppColor.backgroundAlt)
                RoundedRectangle(cornerRadius: 10)
                    .fill(AppGradient.primary)
                    .frame(height: geo.size.height * CGFloat(frac))
                Text(String(format: "%.0f%% of full depth", frac * 100))
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(AppColor.onPrimary)
                    .padding(.bottom, 8)
            }
        }
        .frame(height: 70)
    }
}

// MARK: - 06 Top-Up Calculator

struct TopUpCalcView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var toast: String?
    @State private var addedThicknessCm: Double = 3
    @State private var fullReplace = false

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: "Top-Up Calc") { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let z = zone.wrappedValue
        let thicknessM = fullReplace ? z.material.fullLayerDepth : addedThicknessCm / 100.0
        let vol = RiskEngine.volume(areaM2: z.area, thicknessM: thicknessM, material: z.material)

        SectionHeader(title: "Dry material needed",
                      subtitle: fullReplace ? "Full replacement layer" : "Top-up layer for \(z.name)",
                      icon: "cube.box.fill", accent: AppColor.primary)

        Card {
            VStack(alignment: .leading, spacing: 14) {
                AppToggleRow(title: "Full replacement", subtitle: "Use the material's full layer depth",
                             icon: "arrow.triangle.2.circlepath", isOn: $fullReplace, accent: AppColor.error)
                NumberField(title: "Zone area", value: areaBinding(zone.area, data.unitSystem),
                            suffix: data.unitSystem.areaSuffix, icon: "square.dashed")
                if !fullReplace {
                    AppSlider(title: "Added thickness", value: $addedThicknessCm,
                              range: 1...15, step: 0.5, suffix: "cm", accent: AppColor.primary)
                } else {
                    ValueRow(label: "Full layer depth",
                             value: String(format: "%.0f cm", z.material.fullLayerDepth * 100),
                             color: AppColor.primary, strong: true)
                }
                ChipPicker(title: "Material", items: LitterMaterial.allCases, selection: zone.material,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.secondary)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Result", icon: "function", accent: AppColor.tertiary)
                ValueRow(label: "Volume",
                         value: String(format: "%.3f %@", data.unitSystem.volume(fromMetricM3: vol.volumeM3), data.unitSystem.volumeSuffix),
                         color: AppColor.primary, strong: true)
                ValueRow(label: "≈ Bags (40 L)", value: String(format: "%.1f bags", vol.bags), color: AppColor.secondary, strong: true)
                ValueRow(label: "≈ Weight", value: String(format: "%.0f kg", vol.weightKg), color: AppColor.textBody)
            }
        }

        VStack(spacing: 10) {
            AppButton(title: fullReplace ? "Log full change" : "Log top-up",
                      icon: fullReplace ? "arrow.triangle.2.circlepath" : "plus",
                      kind: fullReplace ? .danger : .primary) {
                if fullReplace { data.recordChange(zoneID: zoneID) }
                else { data.recordTopUp(zoneID: zoneID) }
                // Record the material cost too.
                var ce = CostEntry()
                ce.isFullChange = fullReplace
                ce.material = z.material
                ce.bags = vol.bags
                ce.costPerBag = data.costPerBag
                ce.zoneName = z.name
                data.addCost(ce)
                flashToast($toast, "Logged + cost saved")
            }
            LinkButton("Material cost log", icon: "dollarsign.circle.fill", kind: .ghost) { MaterialCostView() }
        }
        DisclaimerNote()
    }
}

// MARK: - 07 Turn & Aerate

struct TurnAerateView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var toast: String?

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: "Turn & Aerate") { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let c = data.cycle(for: zone.wrappedValue)
        SectionHeader(title: "Break the crust",
                      subtitle: "Turning releases trapped damp and ammonia.",
                      icon: "arrow.up.arrow.down", accent: AppColor.secondary)

        Card {
            VStack(alignment: .leading, spacing: 12) {
                ValueRow(label: "Last turn", value: Fmt.relative(zone.wrappedValue.lastTurn), color: AppColor.secondary)
                ValueRow(label: "Turn due", value: Fmt.days(c.daysToTurn),
                         color: c.daysToTurn < 0 ? AppColor.error : AppColor.tertiary, strong: true)
                ValueRow(label: "Current crust", value: zone.wrappedValue.caking.label,
                         color: zone.wrappedValue.caking == .loose ? AppColor.tertiary : AppColor.warn)
            }
        }

        Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Turning schedule", icon: "calendar", accent: AppColor.primary)
                ForEach(scheduleItems, id: \.0) { item in
                    HStack(spacing: 10) {
                        Image(systemName: item.2).font(.system(size: 14, weight: .bold)).foregroundColor(AppColor.secondary)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.0).font(AppFont.value).foregroundColor(AppColor.textHeading)
                            Text(item.1).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                        }
                        Spacer()
                    }
                }
            }
        }

        AppButton(title: "Mark turned", icon: "checkmark", kind: .secondary) {
            data.recordTurn(zoneID: zoneID); flashToast($toast, "Turned & aerated")
        }
        DisclaimerNote()
    }

    private var scheduleItems: [(String, String, String)] {
        [("Every \(data.method.turnIntervalDays) days", "Turn the whole bed for \(data.method.label.lowercased())", "arrow.up.arrow.down"),
         ("Break the crust", "Rake any caked patches so air gets in", "square.grid.4x3.fill"),
         ("After rain / damp", "Turn sooner if humidity spikes", "cloud.rain.fill"),
         ("Under the roost", "Heaviest droppings — turn first", "powersleep")]
    }
}
