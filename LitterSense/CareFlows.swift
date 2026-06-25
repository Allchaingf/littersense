//
//  CareFlows.swift
//  LitterSense
//
//  The Care tab hub plus the care-action screens it routes to:
//  Wet Spot Fix (08), Ventilation Link (09), Foot & Egg Health (10),
//  Material Cost (11), Marker Photo (12) and Daily Check (14).
//  Everything here is iOS 14 compatible.
//

import SwiftUI

// MARK: - Care tab (hub)

struct CareTabView: View {
    @EnvironmentObject var data: AppData
    @State private var toast: String?

    var body: some View {
        NavigationView {
            FormScreen(title: "Care", displayMode: .large) {
                if data.zones.isEmpty {
                    EmptyStateView(icon: "leaf.fill",
                                   title: "No zones yet",
                                   message: "Add a floor zone on the Board tab, then log assessments and care here.")
                        .padding(.top, 14)
                    coopSection
                } else {
                    ZoneSelector()
                    todaySection
                    if let z = data.selectedZone { zoneSection(z) }
                    coopSection
                    DisclaimerNote()
                }
            }
            .toast($toast)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    // Coop-wide jobs that don't need a specific zone.
    private var coopSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Whole coop", subtitle: "Air, wet spots and bird health",
                          icon: "house.fill", accent: AppColor.secondary)
            NavRow("Ventilation link", subtitle: data.ventilation.label + " · clears moisture & ammonia",
                   icon: "wind", color: AppColor.tertiary) { VentilationLinkView() }
            NavRow("Wet spot fix", subtitle: "Dry out and replace local wet patches",
                   icon: "drop.triangle.fill", color: AppColor.signal) { WetSpotFixView() }
            NavRow("Foot & egg health", subtitle: consequenceSubtitle,
                   icon: "pawprint.fill", color: AppColor.error) { FootEggHealthView() }
            NavRow("Material cost", subtitle: "\(data.currency)\(String(format: "%.0f", data.totalCost)) logged so far",
                   icon: "dollarsign.circle.fill", color: AppColor.primary) { MaterialCostView() }
        }
    }

    private var consequenceSubtitle: String {
        let open = data.consequences.filter { !$0.resolved }.count
        return open == 0 ? "No open issues" : "\(open) open issue\(open == 1 ? "" : "s")"
    }

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Today", subtitle: "Walk the floor and act on the worst zone",
                          icon: "checkmark.circle.fill", accent: AppColor.tertiary)
            NavRow("Daily check", subtitle: lastDailyCheck, icon: "list.bullet", color: AppColor.tertiary) {
                DailyCheckView()
            }
            NavRow("Ammonia risk", subtitle: "Overall \(Int(data.overallRiskIndex.rounded()))/100 · \(data.overallRiskLevel.label)",
                   icon: "exclamationmark.triangle.fill", color: data.overallRiskLevel.color) {
                AmmoniaRiskView()
            }
        }
    }

    private var lastDailyCheck: String {
        if let e = data.events.first(where: { $0.kind == .dailyCheck }) {
            return "Last done \(Fmt.relative(e.date))"
        }
        return "Not done yet today"
    }

    private func zoneSection(_ z: Zone) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: z.name, subtitle: "Assess and maintain this zone",
                          icon: z.material.icon, accent: AppColor.primary)
            NavRow("Assess litter", subtitle: "Moisture, crust and smell",
                   icon: "drop.fill", color: AppColor.primary) { AssessmentView(zoneID: z.id) }
            NavRow("Top-up calc", subtitle: "Dry material to add",
                   icon: "plus", color: AppColor.primary) { TopUpCalcView(zoneID: z.id) }
            NavRow("Turn & aerate", subtitle: "Break the crust",
                   icon: "arrow.up.arrow.down", color: AppColor.secondary) { TurnAerateView(zoneID: z.id) }
            NavRow("Deep-litter cycle", subtitle: "Layer, maturity & refresh",
                   icon: "square.stack.3d.up.fill", color: AppColor.secondary) { DeepLitterCycleView(zoneID: z.id) }
            NavRow("Marker photos", subtitle: "Before / after with notes",
                   icon: "camera.fill", color: AppColor.primary) { MarkerPhotoView(zoneID: z.id) }
        }
    }
}

// MARK: - 08 Wet Spot Fix

enum WetCause: String, CaseIterable, Identifiable {
    case drinker, leak, spill, condensation, broken
    var id: String { rawValue }
    var label: String {
        switch self {
        case .drinker: return "Under drinker"
        case .leak: return "Roof / wall leak"
        case .spill: return "Spill event"
        case .condensation: return "Condensation"
        case .broken: return "Broken drinker"
        }
    }
    var icon: String {
        switch self {
        case .drinker: return "drop.fill"
        case .leak: return "cloud.rain.fill"
        case .spill: return "drop.triangle.fill"
        case .condensation: return "cloud.fog.fill"
        case .broken: return "wrench.fill"
        }
    }
    var cause: String {
        switch self {
        case .drinker: return "Splash and drips from the drinker soak the litter directly below it."
        case .leak: return "Rain finds its way in above and tracks down to a low point on the floor."
        case .spill: return "A knocked drinker or feeder dumped water onto the bedding."
        case .condensation: return "Warm, moist air condenses on cold surfaces and drips overnight."
        case .broken: return "A cracked or stuck-open drinker leaks continuously."
        }
    }
    var steps: [String] {
        switch self {
        case .drinker:
            return ["Lift the drinker onto blocks or hang it to head height",
                    "Scoop out the wet, capped litter to bare floor",
                    "Let the patch air-dry, then refill with fresh dry material",
                    "Add a wider drip tray or move the drinker off the bedding"]
        case .leak:
            return ["Trace the wet patch up to the entry point and stop the leak",
                    "Remove all soaked litter from the affected area",
                    "Dry the floor fully before re-bedding",
                    "Re-bed and watch the spot after the next rain"]
        case .spill:
            return ["Soak up standing water with dry shavings or a towel",
                    "Remove the saturated clump",
                    "Refill and fluff the patch",
                    "Secure the drinker so it can't tip again"]
        case .condensation:
            return ["Improve airflow to carry moist air out",
                    "Add insulation to the cold surface if you can",
                    "Replace any damp litter under the drip line",
                    "Reduce flock moisture sources (open waterers)"]
        case .broken:
            return ["Shut off or replace the faulty drinker",
                    "Strip out the continuously-wet litter",
                    "Dry and re-bed once the supply is fixed",
                    "Check the seal / valve before refilling"]
        }
    }
}

struct WetSpotFixView: View {
    var zoneID: UUID? = nil
    @EnvironmentObject var data: AppData
    @State private var cause: WetCause = .drinker
    @State private var prevention: Set<String> = []
    @State private var toast: String?

    private let preventionItems = [
        "Drinkers raised off the bedding",
        "Drip trays under every waterer",
        "Vents open to carry damp away",
        "Deep enough litter to absorb spills",
        "Quick mop-up kit kept by the coop"
    ]

    var body: some View {
        FormScreen(title: "Wet Spot Fix") {
            SectionHeader(title: "Local wet patches",
                          subtitle: "Find the source, dry out, replace the spot.",
                          icon: "drop.triangle.fill", accent: AppColor.signal)

            if !data.zones.isEmpty { ZoneSelector() }

            ChipPicker(title: "Likely cause", items: WetCause.allCases, selection: $cause,
                       label: { $0.label }, icon: { $0.icon }, accent: AppColor.signal)

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: cause.label, subtitle: cause.cause, icon: cause.icon, accent: AppColor.signal)
                    ForEach(Array(cause.steps.enumerated()), id: \.offset) { idx, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(idx + 1)")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(AppColor.signal))
                            Text(step).font(AppFont.body(14)).foregroundColor(AppColor.textBody)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Prevention", subtitle: "Tap to tick off what's in place",
                                  icon: "shield.fill", accent: AppColor.tertiary)
                    ForEach(preventionItems, id: \.self) { item in
                        Button(action: {
                            Haptics.tap()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                if prevention.contains(item) { prevention.remove(item) } else { prevention.insert(item) }
                            }
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: prevention.contains(item) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(prevention.contains(item) ? AppColor.tertiary : AppColor.textInactive)
                                Text(item).font(AppFont.body(14)).foregroundColor(AppColor.textBody)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }

            if let z = data.selectedZone {
                AppButton(title: "Apply spot fix to \(z.name)", icon: "checkmark", kind: .signal) {
                    data.recordTopUp(zoneID: z.id)
                    data.logEvent(.toppedUp, zone: z, note: "Wet spot fix · \(cause.label)")
                    flashToast($toast, "Spot fixed & logged")
                }
            }
            DisclaimerNote()
        }
        .toast($toast)
        .onAppear { if let id = zoneID { data.selectedZoneID = id } }
    }
}

// MARK: - 09 Ventilation Link

enum VentMode: String, CaseIterable, Identifiable {
    case cold, mild, hot
    var id: String { rawValue }
    var label: String {
        switch self {
        case .cold: return "Cold weather"
        case .mild: return "Mild"
        case .hot: return "Hot weather"
        }
    }
    var icon: String {
        switch self {
        case .cold: return "snowflake"
        case .mild: return "wind"
        case .hot: return "sun.max.fill"
        }
    }
    var guidance: String {
        switch self {
        case .cold: return "Ventilate high (ridge / upper vents) to let damp air rise out — without a cold draught blowing across the roosting birds at floor level."
        case .mild: return "Keep a steady cross-flow. Open vents on both sides so moisture and ammonia are carried straight out."
        case .hot: return "Maximise airflow: open everything, add low and high vents to drive a chimney effect and keep birds cool and the floor dry."
        }
    }
}

struct VentilationLinkView: View {
    @EnvironmentObject var data: AppData
    @State private var mode: VentMode = .mild
    @State private var toast: String?

    var body: some View {
        FormScreen(title: "Ventilation Link") {
            SectionHeader(title: "Air clears the floor",
                          subtitle: "When moisture & ammonia rise, increase ventilation.",
                          icon: "wind", accent: AppColor.tertiary)

            ChipPicker(title: "Coop ventilation", items: Ventilation.allCases, selection: $data.ventilation,
                       label: { $0.label }, icon: { $0.icon }, accent: AppColor.tertiary)
            InfoBanner(text: data.ventilation.note,
                       color: data.ventilation == .poor ? AppColor.error : AppColor.tertiary,
                       icon: "wind")

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Effect on risk", icon: "function", accent: AppColor.primary)
                    RiskMeter(index: data.overallRiskIndex)
                    ValueRow(label: "Ammonia multiplier",
                             value: String(format: "×%.1f", data.ventilation.multiplier),
                             color: data.ventilation == .poor ? AppColor.error : AppColor.tertiary, strong: true)
                    if data.overallRiskIndex >= data.attentionThreshold && data.ventilation != .good {
                        InfoBanner(text: "Risk is elevated and ventilation isn't at its best — open more vents now to pull moisture out.",
                                   color: AppColor.warn)
                    } else {
                        InfoBanner(text: "Airflow is keeping pace with the current moisture level.",
                                   color: AppColor.tertiary, icon: "checkmark.seal.fill")
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Seasonal mode", icon: "thermometer", accent: AppColor.secondary)
                    ChipPicker(title: nil, items: VentMode.allCases, selection: $mode,
                               label: { $0.label }, icon: { $0.icon }, accent: AppColor.secondary)
                    Text(mode.guidance).font(AppFont.body(14)).foregroundColor(AppColor.textBody)
                }
            }

            AppButton(title: "Mark ventilated", icon: "wind", kind: .tertiary) {
                data.logEvent(.ventilated, zone: nil, note: "Ventilation set to \(data.ventilation.label) · \(mode.label)")
                flashToast($toast, "Ventilation logged")
            }
            DisclaimerNote()
        }
        .toast($toast)
    }
}

// MARK: - 10 Foot & Egg Health

struct FootEggHealthView: View {
    @EnvironmentObject var data: AppData
    @State private var kind: ConsequenceKind = .footpad
    @State private var zoneName: String = ""
    @State private var note: String = ""
    @State private var toast: String?

    var body: some View {
        FormScreen(title: "Foot & Egg Health") {
            SectionHeader(title: "Health from the floor up",
                          subtitle: "Wet, caked or ammonia litter shows up on feet, eggs and breathing.",
                          icon: "pawprint.fill", accent: AppColor.error)

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Log an issue", icon: "plus.circle.fill", accent: AppColor.signal)
                    ChipPicker(title: "Type", items: ConsequenceKind.allCases, selection: $kind,
                               label: { $0.label }, icon: { $0.icon }, accent: AppColor.signal)
                    InfoBanner(text: kind.cause, color: kind.color, icon: kind.icon)
                    AppTextField(title: "Zone (optional)", text: $zoneName,
                                 placeholder: data.worstZone?.name ?? "e.g. By drinkers", icon: "mappin")
                    AppTextField(title: "Note", text: $note, placeholder: "What you noticed", icon: "pencil")
                    AppButton(title: "Add to log", icon: "checkmark", kind: .signal) {
                        var c = ConsequenceLog()
                        c.kind = kind
                        c.zoneName = zoneName.isEmpty ? (data.worstZone?.name ?? "") : zoneName
                        c.note = note
                        data.addConsequence(c)
                        zoneName = ""; note = ""
                        flashToast($toast, "Issue logged")
                    }
                }
            }

            SectionHeader(title: "Logged issues", subtitle: "\(data.consequences.count) total",
                          icon: "list.bullet", accent: AppColor.primary)
            if data.consequences.isEmpty {
                EmptyStateView(icon: "checkmark.seal.fill",
                               title: "Nothing logged",
                               message: "Healthy flock — no foot, egg or respiratory issues recorded.")
            } else {
                ForEach(data.consequences) { c in
                    consequenceRow(c)
                }
            }
            DisclaimerNote()
        }
        .toast($toast)
    }

    private func consequenceRow(_ c: ConsequenceLog) -> some View {
        Card(padding: 12) {
            HStack(spacing: 12) {
                IconBadge(icon: c.kind.icon, color: c.kind.color, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.kind.label).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    if !c.zoneName.isEmpty || !c.note.isEmpty {
                        Text([c.zoneName, c.note].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(AppFont.caption).foregroundColor(AppColor.textSecondary).lineLimit(2)
                    }
                    Text(Fmt.relative(c.date)).font(AppFont.caption).foregroundColor(AppColor.textInactive)
                }
                Spacer()
                Button(action: { withAnimation { data.toggleResolved(c) } }) {
                    Image(systemName: c.resolved ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(c.resolved ? AppColor.tertiary : AppColor.textInactive)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .contextMenu {
                Button(action: { data.toggleResolved(c) }) {
                    Label(c.resolved ? "Mark open" : "Mark resolved", systemImage: "checkmark")
                }
                Button(action: { withAnimation { data.deleteConsequence(c) } }) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}

// MARK: - 11 Material Cost

struct MaterialCostView: View {
    @EnvironmentObject var data: AppData
    @State private var material: LitterMaterial = .woodShavings
    @State private var bags: Double = 1
    @State private var costPerBag: Double = 8
    @State private var isFullChange = false
    @State private var zoneName: String = ""
    @State private var toast: String?

    private var topUpTotal: Double { data.costs.filter { !$0.isFullChange }.reduce(0) { $0 + $1.total } }
    private var changeTotal: Double { data.costs.filter { $0.isFullChange }.reduce(0) { $0 + $1.total } }

    var body: some View {
        FormScreen(title: "Material Cost") {
            SectionHeader(title: "Bedding spend",
                          subtitle: "Top-ups and full changes over time.",
                          icon: "dollarsign.circle.fill", accent: AppColor.primary)

            HStack(spacing: 12) {
                StatPill(title: "Total", value: money(data.totalCost), color: AppColor.primary, icon: "creditcard.fill")
                StatPill(title: "Top-ups", value: money(topUpTotal), color: AppColor.secondary, icon: "plus")
                StatPill(title: "Changes", value: money(changeTotal), color: AppColor.signal, icon: "arrow.triangle.2.circlepath")
            }

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Add purchase", icon: "cart.fill", accent: AppColor.primary)
                    ChipPicker(title: "Material", items: LitterMaterial.allCases, selection: $material,
                               label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                    HStack(spacing: 12) {
                        NumberField(title: "Bags", value: $bags, suffix: "bags", icon: "shippingbox.fill")
                        NumberField(title: "Cost / bag", value: $costPerBag, suffix: data.currency, icon: "tag.fill")
                    }
                    AppToggleRow(title: "Full change", subtitle: "Whole-floor replacement, not a top-up",
                                 icon: "arrow.triangle.2.circlepath", isOn: $isFullChange, accent: AppColor.signal)
                    AppTextField(title: "Zone (optional)", text: $zoneName, placeholder: "e.g. By drinkers", icon: "mappin")
                    ValueRow(label: "Line total", value: money(bags * costPerBag), color: AppColor.primary, strong: true)
                    AppButton(title: "Add cost", icon: "checkmark", kind: .primary) {
                        var c = CostEntry()
                        c.material = material; c.bags = bags; c.costPerBag = costPerBag
                        c.isFullChange = isFullChange; c.zoneName = zoneName
                        data.addCost(c)
                        zoneName = ""
                        flashToast($toast, "Cost added")
                    }
                }
            }

            SectionHeader(title: "History", subtitle: "\(data.costs.count) entries",
                          icon: "list.bullet", accent: AppColor.secondary)
            if data.costs.isEmpty {
                EmptyStateView(icon: "cart", title: "No purchases yet",
                               message: "Log bedding you buy to track running cost.")
            } else {
                ForEach(data.costs) { c in costRow(c) }
            }
            DisclaimerNote()
        }
        .toast($toast)
        .onAppear { costPerBag = data.costPerBag; material = data.material }
    }

    private func costRow(_ c: CostEntry) -> some View {
        Card(padding: 12) {
            HStack(spacing: 12) {
                IconBadge(icon: c.isFullChange ? "arrow.triangle.2.circlepath" : "plus",
                          color: c.isFullChange ? AppColor.signal : AppColor.primary, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(c.material.label) · \(NumberField.format(c.bags)) bags")
                        .font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    Text("\(c.isFullChange ? "Full change" : "Top-up")\(c.zoneName.isEmpty ? "" : " · \(c.zoneName)") · \(Fmt.relative(c.date))")
                        .font(AppFont.caption).foregroundColor(AppColor.textSecondary).lineLimit(1)
                }
                Spacer()
                Text(money(c.total)).font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundColor(AppColor.primary)
            }
            .contextMenu {
                Button(action: { withAnimation { data.deleteCost(c) } }) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func money(_ v: Double) -> String { "\(data.currency)\(String(format: "%.2f", v))" }
}

// MARK: - 12 Marker Photo

struct MarkerPhotoView: View {
    let zoneID: UUID
    @EnvironmentObject var data: AppData
    @State private var showPicker = false
    @State private var noteText = ""
    @State private var toast: String?

    var body: some View {
        Group {
            if let zone = data.binding(zoneID) {
                FormScreen(title: "Marker Photos") { content(zone) }
            } else { MissingZoneCard() }
        }
        .toast($toast)
        .sheet(isPresented: $showPicker) {
            ImagePicker { image in
                if let name = PhotoStore.save(image) {
                    data.appendZoneHistory(zoneID, kind: .assessed, photoFile: name,
                                           note: noteText.isEmpty ? data.selectedZone?.moisture.label ?? "" : noteText)
                    noteText = ""
                    flashToast($toast, "Photo saved")
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ zone: Binding<Zone>) -> some View {
        let z = zone.wrappedValue
        let photos = z.history.filter { $0.photoFile != nil }

        SectionHeader(title: z.name,
                      subtitle: "Before / after shots with moisture notes.",
                      icon: "camera.fill", accent: AppColor.primary)

        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    MoistureBadge(moisture: z.moisture)
                    Spacer()
                    Text("\(photos.count) photo\(photos.count == 1 ? "" : "s")")
                        .font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                }
                AppTextField(title: "Note for next shot", text: $noteText,
                             placeholder: "e.g. after top-up", icon: "pencil")
                AppButton(title: "Add photo", icon: "camera.fill", kind: .primary) { showPicker = true }
            }
        }

        if photos.isEmpty {
            EmptyStateView(icon: "photo.on.rectangle",
                           title: "No photos yet",
                           message: "Capture the litter now, then again after care to see the difference.")
        } else {
            ForEach(photos) { a in
                Card(padding: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        PhotoThumb(file: a.photoFile, height: 180)
                        HStack(spacing: 8) {
                            MoistureBadge(moisture: a.moisture)
                            if a.ammoniaSmell {
                                Text("AMMONIA").font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white).padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Capsule().fill(AppColor.error))
                            }
                            Spacer()
                            Text(Fmt.relative(a.date)).font(AppFont.caption).foregroundColor(AppColor.textInactive)
                        }
                        if !a.note.isEmpty {
                            Text(a.note).font(AppFont.body(13)).foregroundColor(AppColor.textBody)
                        }
                        Button(action: { deletePhoto(zone, a) }) {
                            HStack(spacing: 6) {
                                Image(systemName: "trash").font(.system(size: 13, weight: .bold))
                                Text("Delete").font(.system(size: 13, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(AppColor.error)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        DisclaimerNote()
    }

    private func deletePhoto(_ zone: Binding<Zone>, _ a: Assessment) {
        PhotoStore.delete(a.photoFile)
        withAnimation { zone.wrappedValue.history.removeAll { $0.id == a.id } }
        Haptics.success()
    }
}

// MARK: - 14 Daily Check

struct DailyCheckView: View {
    @EnvironmentObject var data: AppData
    @State private var checked: Set<Int> = []
    @State private var toast: String?

    private let items: [(String, String, String)] = [
        ("Dry by the drinkers", "No wet halo under the waterers", "drop.fill"),
        ("No crust or matting", "Surface still loose and fluffy", "square.grid.2x2"),
        ("No ammonia smell", "Air at floor level smells clean", "wind"),
        ("Enough litter depth", "Bedding still covers the floor well", "square.stack.3d.up.fill"),
        ("Vents working", "Airflow carrying moisture out", "arrow.up.right")
    ]

    var body: some View {
        FormScreen(title: "Daily Check") {
            SectionHeader(title: "Floor walk",
                          subtitle: "A quick pass — tick what's good.",
                          icon: "list.bullet", accent: AppColor.tertiary)

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("\(checked.count) / \(items.count) OK")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(checked.count == items.count ? AppColor.tertiary : AppColor.primary)
                        Spacer()
                        if let e = data.events.first(where: { $0.kind == .dailyCheck }) {
                            Text("Last: \(Fmt.relative(e.date))").font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                        }
                    }
                    ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                        Button(action: { toggle(idx) }) {
                            HStack(spacing: 12) {
                                Image(systemName: checked.contains(idx) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(checked.contains(idx) ? AppColor.tertiary : AppColor.textInactive)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.0).font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                                    Text(item.1).font(AppFont.caption).foregroundColor(AppColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: item.2).font(.system(size: 15, weight: .bold)).foregroundColor(AppColor.tertiary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }

            AppButton(title: "Mark check complete", icon: "checkmark.seal.fill", kind: .tertiary) {
                data.logEvent(.dailyCheck, zone: nil, note: "\(checked.count)/\(items.count) points OK")
                flashToast($toast, "Daily check logged")
                withAnimation { checked.removeAll() }
            }
            DisclaimerNote()
        }
        .toast($toast)
    }

    private func toggle(_ idx: Int) {
        Haptics.tap()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            if checked.contains(idx) { checked.remove(idx) } else { checked.insert(idx) }
        }
    }
}
