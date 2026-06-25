//
//  Models.swift
//  LitterSense
//
//  Data models, the ammonia / caking risk engine, the deep-litter cycle
//  math, the dry-material volume calculator, the on-disk persistence
//  store (JSON) and the notification manager.
//

import SwiftUI
import Combine
import UserNotifications

// MARK: - Core enums

/// Litter material — drives absorbency (lower absorbency → higher risk).
enum LitterMaterial: String, Codable, CaseIterable, Identifiable {
    case straw, woodShavings, hemp, sand
    var id: String { rawValue }

    var label: String {
        switch self {
        case .straw: return "Straw"
        case .woodShavings: return "Wood shavings"
        case .hemp: return "Hemp"
        case .sand: return "Sand"
        }
    }
    var icon: String {
        switch self {
        case .straw: return "leaf.fill"
        case .woodShavings: return "square.grid.2x2.fill"
        case .hemp: return "leaf.fill"
        case .sand: return "circle.grid.3x3.fill"
        }
    }
    /// 0.5 (poor) … 1.0 (excellent) absorbency. Higher absorbs more moisture.
    var absorbency: Double {
        switch self {
        case .straw: return 0.55
        case .woodShavings: return 0.85
        case .hemp: return 0.95
        case .sand: return 0.70
        }
    }
    var careNote: String {
        switch self {
        case .straw: return "Cheap and warm but mats and holds damp — turn often."
        case .woodShavings: return "Very absorbent and low-dust; the deep-litter favourite."
        case .hemp: return "Top absorbency, composts fast — premium price."
        case .sand: return "Drains and stays dry; sift droppings daily like a litter tray."
        }
    }
    /// Recommended full litter layer depth in metres for this material.
    var fullLayerDepth: Double {
        switch self {
        case .straw: return 0.15
        case .woodShavings: return 0.12
        case .hemp: return 0.10
        case .sand: return 0.08
        }
    }
}

/// Maintenance method — drives the cycle behaviour & cadence.
enum LitterMethod: String, Codable, CaseIterable, Identifiable {
    case deepLitter, frequentChange, sandSift
    var id: String { rawValue }

    var label: String {
        switch self {
        case .deepLitter: return "Deep litter"
        case .frequentChange: return "Frequent change"
        case .sandSift: return "Sand (sift)"
        }
    }
    var icon: String {
        switch self {
        case .deepLitter: return "square.stack.3d.up.fill"
        case .frequentChange: return "arrow.triangle.2.circlepath"
        case .sandSift: return "circle.grid.3x3.fill"
        }
    }
    var detail: String {
        switch self {
        case .deepLitter: return "Build layers, turn to compost in place; full change rarely."
        case .frequentChange: return "Thin layer, remove and replace on a short cycle."
        case .sandSift: return "Sift droppings out daily; top up sand occasionally."
        }
    }
    /// Days between recommended top-ups under normal conditions.
    var topUpIntervalDays: Int {
        switch self {
        case .deepLitter: return 14
        case .frequentChange: return 7
        case .sandSift: return 21
        }
    }
    /// Days between recommended turns (crust-breaking / aeration).
    var turnIntervalDays: Int {
        switch self {
        case .deepLitter: return 4
        case .frequentChange: return 10
        case .sandSift: return 2
        }
    }
    /// Days between recommended full changes.
    var changeIntervalDays: Int {
        switch self {
        case .deepLitter: return 180
        case .frequentChange: return 21
        case .sandSift: return 365
        }
    }
}

/// Ventilation quality — multiplies ammonia retention.
enum Ventilation: String, Codable, CaseIterable, Identifiable {
    case good, moderate, poor
    var id: String { rawValue }
    var label: String {
        switch self {
        case .good: return "Good"
        case .moderate: return "Moderate"
        case .poor: return "Poor"
        }
    }
    var icon: String { "wind" }
    /// Ammonia multiplier — poor ventilation traps gas.
    var multiplier: Double {
        switch self {
        case .good: return 0.8
        case .moderate: return 1.0
        case .poor: return 1.3
        }
    }
    var note: String {
        switch self {
        case .good: return "Cross-flow clears moisture and ammonia well."
        case .moderate: return "Some air exchange; watch on damp days."
        case .poor: return "Stale air traps moisture — ammonia builds fast."
        }
    }
}

/// Per-zone moisture reading.
enum Moisture: String, Codable, CaseIterable, Identifiable {
    case dry, slightlyDamp, wet
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dry: return "Dry"
        case .slightlyDamp: return "Slightly damp"
        case .wet: return "Wet"
        }
    }
    var icon: String {
        switch self {
        case .dry: return "sun.max.fill"
        case .slightlyDamp: return "drop.fill"
        case .wet: return "drop.triangle.fill"
        }
    }
    var color: Color {
        switch self {
        case .dry: return AppColor.ok
        case .slightlyDamp: return AppColor.warn
        case .wet: return AppColor.error
        }
    }
    /// 0…1 moisture severity feeding the risk engine.
    var severity: Double {
        switch self {
        case .dry: return 0.10
        case .slightlyDamp: return 0.55
        case .wet: return 1.0
        }
    }
}

/// Per-zone crust / caking level.
enum Caking: String, Codable, CaseIterable, Identifiable {
    case loose, crusting, caked
    var id: String { rawValue }
    var label: String {
        switch self {
        case .loose: return "Loose"
        case .crusting: return "Crusting"
        case .caked: return "Caked / matted"
        }
    }
    var icon: String {
        switch self {
        case .loose: return "aqi.low"
        case .crusting: return "square.grid.2x2"
        case .caked: return "square.grid.4x3.fill"
        }
    }
    /// 0…1 contribution to risk (a sealed crust traps moisture/ammonia).
    var severity: Double {
        switch self {
        case .loose: return 0.0
        case .crusting: return 0.4
        case .caked: return 0.85
        }
    }
}

/// Overall computed risk band.
enum RiskLevel: String, Codable, CaseIterable, Identifiable {
    case ok, attention, danger
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ok: return "Dry / OK"
        case .attention: return "Attention"
        case .danger: return "Ammonia risk"
        }
    }
    var short: String {
        switch self {
        case .ok: return "OK"
        case .attention: return "Watch"
        case .danger: return "Risk"
        }
    }
    var color: Color {
        switch self {
        case .ok: return AppColor.ok
        case .attention: return AppColor.warn
        case .danger: return AppColor.error
        }
    }
    var icon: String {
        switch self {
        case .ok: return "checkmark.circle.fill"
        case .attention: return "exclamationmark.circle.fill"
        case .danger: return "exclamationmark.triangle.fill"
        }
    }
    static func from(index: Double) -> RiskLevel {
        if index >= 66 { return .danger }
        if index >= 33 { return .attention }
        return .ok
    }
}

/// The recommended action of the day.
enum LitterAction: String, Codable, CaseIterable, Identifiable {
    case topUp, turnFluff, ventilate, fullChange
    var id: String { rawValue }
    var label: String {
        switch self {
        case .topUp: return "Top up"
        case .turnFluff: return "Turn & fluff"
        case .ventilate: return "Ventilate"
        case .fullChange: return "Full change"
        }
    }
    var icon: String {
        switch self {
        case .topUp: return "plus"
        case .turnFluff: return "arrow.up.arrow.down"
        case .ventilate: return "wind"
        case .fullChange: return "arrow.triangle.2.circlepath"
        }
    }
    var color: Color {
        switch self {
        case .topUp: return AppColor.primary
        case .turnFluff: return AppColor.secondary
        case .ventilate: return AppColor.tertiary
        case .fullChange: return AppColor.error
        }
    }
    var detail: String {
        switch self {
        case .topUp: return "Add a layer of fresh dry material to absorb moisture."
        case .turnFluff: return "Break the crust and turn the litter to release trapped damp."
        case .ventilate: return "Open vents / increase airflow to clear moisture and ammonia."
        case .fullChange: return "Strip the floor and lay fresh litter — it is past saving."
        }
    }
}

enum ZonePreset: String, CaseIterable, Identifiable {
    case byDrinkers, underRoost, walkway, nestBoxes
    var id: String { rawValue }
    var label: String {
        switch self {
        case .byDrinkers: return "By drinkers"
        case .underRoost: return "Under roost"
        case .walkway: return "Walkway"
        case .nestBoxes: return "Nest boxes"
        }
    }
    var icon: String {
        switch self {
        case .byDrinkers: return "drop.fill"
        case .underRoost: return "powersleep"
        case .walkway: return "figure.walk"
        case .nestBoxes: return "square.grid.2x2.fill"
        }
    }
}

enum AssessKind: String, Codable, CaseIterable, Identifiable {
    case assessed, toppedUp, turned, changed, ventilated, dailyCheck
    var id: String { rawValue }
    var label: String {
        switch self {
        case .assessed: return "Assessed"
        case .toppedUp: return "Topped up"
        case .turned: return "Turned"
        case .changed: return "Full change"
        case .ventilated: return "Ventilated"
        case .dailyCheck: return "Daily check"
        }
    }
    var icon: String {
        switch self {
        case .assessed: return "drop.fill"
        case .toppedUp: return "plus"
        case .turned: return "arrow.up.arrow.down"
        case .changed: return "arrow.triangle.2.circlepath"
        case .ventilated: return "wind"
        case .dailyCheck: return "checkmark.circle.fill"
        }
    }
    var color: Color {
        switch self {
        case .assessed: return AppColor.primary
        case .toppedUp: return AppColor.primary
        case .turned: return AppColor.secondary
        case .changed: return AppColor.error
        case .ventilated: return AppColor.tertiary
        case .dailyCheck: return AppColor.ok
        }
    }
}

enum ConsequenceKind: String, Codable, CaseIterable, Identifiable {
    case footpad, dirtyEgg, respiratory
    var id: String { rawValue }
    var label: String {
        switch self {
        case .footpad: return "Footpad / bumblefoot"
        case .dirtyEgg: return "Dirty / contaminated egg"
        case .respiratory: return "Respiratory irritation"
        }
    }
    var icon: String {
        switch self {
        case .footpad: return "pawprint.fill"
        case .dirtyEgg: return "oval.fill"
        case .respiratory: return "lungs.fill"
        }
    }
    var color: Color {
        switch self {
        case .footpad: return AppColor.signal
        case .dirtyEgg: return AppColor.secondary
        case .respiratory: return AppColor.error
        }
    }
    var cause: String {
        switch self {
        case .footpad: return "Wet, caked or ammonia-burnt litter under foot."
        case .dirtyEgg: return "Damp, dirty floor and nest litter soils the shells."
        case .respiratory: return "Ammonia gas from wet litter irritates airways."
        }
    }
}

enum ReminderType: String, Codable, CaseIterable, Identifiable {
    case checkDrinkers, topUp, turn, ventilate, scheduledChange
    var id: String { rawValue }
    var label: String {
        switch self {
        case .checkDrinkers: return "Check litter by drinkers"
        case .topUp: return "Top up dry material"
        case .turn: return "Turn & aerate litter"
        case .ventilate: return "Ventilate the coop"
        case .scheduledChange: return "Scheduled full change"
        }
    }
    var detail: String {
        switch self {
        case .checkDrinkers: return "Check the litter around the drinkers is still dry."
        case .topUp: return "Add a layer of fresh dry litter where it is damp."
        case .turn: return "Break the crust and turn the deep-litter bed."
        case .ventilate: return "Open vents to clear moisture and ammonia."
        case .scheduledChange: return "Strip and re-lay the coop floor."
        }
    }
    var icon: String {
        switch self {
        case .checkDrinkers: return "drop.fill"
        case .topUp: return "plus"
        case .turn: return "arrow.up.arrow.down"
        case .ventilate: return "wind"
        case .scheduledChange: return "arrow.triangle.2.circlepath"
        }
    }
}

enum UnitSystem: String, Codable, CaseIterable, Identifiable {
    case metric, imperial
    var id: String { rawValue }
    var label: String { self == .metric ? "Metric (m², m³)" : "Imperial (ft², ft³)" }
    var areaSuffix: String { self == .metric ? "m²" : "ft²" }
    var volumeSuffix: String { self == .metric ? "m³" : "ft³" }
    var depthSuffix: String { self == .metric ? "cm" : "in" }

    func area(fromMetric v: Double) -> Double { self == .metric ? v : v * 10.7639 }
    func areaToMetric(_ v: Double) -> Double { self == .metric ? v : v / 10.7639 }
    func volume(fromMetricM3 v: Double) -> Double { self == .metric ? v : v * 35.3147 }
    /// Depth is stored in metres; display in cm (metric) or inches (imperial).
    func depth(fromMetric m: Double) -> Double { self == .metric ? m * 100 : m * 39.3701 }
    func depthToMetric(_ v: Double) -> Double { self == .metric ? v / 100 : v / 39.3701 }
}

// MARK: - Sub-models

/// A single litter assessment / care event for a zone.
struct Assessment: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: AssessKind = .assessed
    var date: Date = Date()
    var moisture: Moisture = .dry
    var caking: Caking = .loose
    var ammoniaSmell: Bool = false
    var note: String = ""
    var photoFile: String?      // filename in Documents, persists across launches
}

/// A logged health consequence linked to litter state.
struct ConsequenceLog: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: ConsequenceKind = .footpad
    var date: Date = Date()
    var zoneName: String = ""
    var note: String = ""
    var resolved: Bool = false
}

/// A material cost entry (top-up or full change).
struct CostEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date = Date()
    var isFullChange: Bool = false
    var material: LitterMaterial = .woodShavings
    var bags: Double = 1
    var costPerBag: Double = 8
    var zoneName: String = ""
    var total: Double { bags * costPerBag }
}

struct Reminder: Identifiable, Codable, Hashable {
    var id = UUID()
    var type: ReminderType = .checkDrinkers
    var date: Date = Date()
    var enabled: Bool = true
    var note: String = ""
}

// MARK: - Zone

struct Zone: Identifiable, Codable {
    var id = UUID()
    var name: String = "New Zone"
    var area: Double = 2.0                  // m² (stored metric)
    var material: LitterMaterial = .woodShavings
    var dateCreated: Date = Date()

    // Current litter state
    var moisture: Moisture = .dry
    var caking: Caking = .loose
    var ammoniaSmell: Bool = false

    // Deep-litter cycle state
    var layerDepth: Double = 0.10           // m, current bedding depth
    var lastTopUp: Date = Date()
    var lastTurn: Date = Date()
    var lastChange: Date = Date()
    var bedStarted: Date = Date()           // when the current bed was laid

    var notes: String = ""
    var history: [Assessment] = []
}

// MARK: - Engine output

struct RiskBreakdown {
    var moistureSeverity: Double    // 0…1 (worst of moisture / caking / smell)
    var densityFactor: Double       // ≥ 1, higher density → higher
    var ventMultiplier: Double      // 0.8 / 1.0 / 1.3
    var absorbencyFactor: Double    // ≥ 1, lower absorbency → higher
    var recencyPenalty: Double      // 0…1 staleness of top-up / turn
    var index: Double               // 0…100
    var level: RiskLevel { RiskLevel.from(index: index) }

    /// Human-readable drivers pushing risk up.
    var drivers: [String]
    /// Health consequences if left unaddressed.
    var consequences: [String]
}

struct CycleState {
    var bedAgeDays: Int
    var sinceTopUpDays: Int
    var sinceTurnDays: Int
    var sinceChangeDays: Int
    var daysToTopUp: Int            // can be negative = overdue
    var daysToTurn: Int
    var daysToChange: Int
    var maturityFraction: Double    // 0…1 lower-layer composting progress
}

struct VolumeResult {
    var areaM2: Double
    var thicknessM: Double
    var volumeM3: Double
    var bags: Double                // 40 L bags
    var weightKg: Double
}

// MARK: - Risk engine

enum RiskEngine {

    static let bagVolumeM3: Double = 0.04   // ~40 L bag

    /// Stocking density in birds per m² of floor.
    static func density(birds: Int, floorAreaM2: Double) -> Double {
        guard floorAreaM2 > 0 else { return 0 }
        return Double(birds) / floorAreaM2
    }

    /// Per-zone ammonia / caking risk on a 0…100 scale.
    static func risk(for zone: Zone,
                     birds: Int,
                     floorAreaM2: Double,
                     ventilation: Ventilation) -> RiskBreakdown {

        // 1. Moisture severity — the worst of moisture, caking and smell.
        var moistureSeverity = max(zone.moisture.severity, zone.caking.severity)
        if zone.ammoniaSmell { moistureSeverity = max(moistureSeverity, 0.8) }

        // 2. Density factor — comfortable ~3 birds/m²; scales up from there.
        let d = density(birds: birds, floorAreaM2: floorAreaM2)
        let densityFactor = 1.0 + max(0, (d - 3.0)) * 0.12      // +12% per extra bird/m²

        // 3. Ventilation multiplier.
        let ventMultiplier = ventilation.multiplier

        // 4. Material absorbency — lower absorbency → higher risk.
        let absorbencyFactor = 1.0 + (1.0 - zone.material.absorbency) * 0.6

        // 5. Recency penalty — stale top-up / turn lets damp accumulate.
        let topUpInterval = 14.0
        let turnInterval = 5.0
        let sinceTopUp = daysBetween(zone.lastTopUp, Date())
        let sinceTurn = daysBetween(zone.lastTurn, Date())
        let topUpStale = min(1.0, Double(sinceTopUp) / topUpInterval)
        let turnStale = min(1.0, Double(sinceTurn) / turnInterval)
        let recencyPenalty = (topUpStale * 0.6 + turnStale * 0.4)

        // Combine. Base from moisture, amplified by the multipliers, plus staleness.
        let core = moistureSeverity * densityFactor * ventMultiplier * absorbencyFactor
        // Normalise: core ranges roughly 0 … ~3.0 at worst.
        var index = (core / 3.0) * 80.0 + recencyPenalty * 20.0
        index = min(100, max(0, index))

        // Drivers & consequences.
        var drivers: [String] = []
        if zone.moisture == .wet { drivers.append("Wet litter (e.g. near drinkers)") }
        else if zone.moisture == .slightlyDamp { drivers.append("Litter is getting damp") }
        if zone.caking == .caked { drivers.append("Caked / matted crust traps moisture") }
        else if zone.caking == .crusting { drivers.append("A crust is forming on the surface") }
        if zone.ammoniaSmell { drivers.append("Ammonia smell already noticeable") }
        if d > 5 { drivers.append("High stocking density (\(String(format: "%.1f", d)) birds/m²)") }
        else if d > 3 { drivers.append("Moderate stocking density") }
        if ventilation == .poor { drivers.append("Poor ventilation traps ammonia") }
        else if ventilation == .moderate && moistureSeverity > 0.4 { drivers.append("Ventilation only moderate for the damp level") }
        if zone.material.absorbency < 0.6 { drivers.append("\(zone.material.label) has low absorbency") }
        if sinceTopUp > Int(topUpInterval) { drivers.append("Overdue a top-up (\(sinceTopUp) days)") }
        if sinceTurn > Int(turnInterval) { drivers.append("Overdue a turn (\(sinceTurn) days)") }
        if drivers.isEmpty { drivers.append("Litter is dry and well managed") }

        var consequences: [String] = []
        let level = RiskLevel.from(index: index)
        if level != .ok {
            consequences.append("Respiratory irritation from ammonia gas")
            consequences.append("Footpad dermatitis / bumblefoot from wet floor")
            consequences.append("Dirty, harder-to-clean eggs")
        }

        return RiskBreakdown(moistureSeverity: moistureSeverity,
                             densityFactor: densityFactor,
                             ventMultiplier: ventMultiplier,
                             absorbencyFactor: absorbencyFactor,
                             recencyPenalty: recencyPenalty,
                             index: index,
                             drivers: drivers,
                             consequences: consequences)
    }

    /// Recommended action of the day for a zone, given its dominant factor.
    static func action(for zone: Zone,
                       risk: RiskBreakdown,
                       ventilation: Ventilation) -> LitterAction {
        // Past saving → full change.
        if risk.index >= 80 || zone.caking == .caked && zone.moisture == .wet {
            return .fullChange
        }
        // Trapped gas with poor air → ventilate first.
        if ventilation == .poor && (zone.ammoniaSmell || risk.moistureSeverity > 0.5) {
            return .ventilate
        }
        // Crust forming → break it up.
        if zone.caking != .loose {
            return .turnFluff
        }
        // Damp but not crusted → add dry material.
        if zone.moisture != .dry {
            return .topUp
        }
        // Staleness dominates.
        if risk.recencyPenalty > 0.6 {
            return zone.caking == .loose ? .topUp : .turnFluff
        }
        return .topUp
    }

    /// Deep-litter cycle math for a zone under a method.
    static func cycle(for zone: Zone, method: LitterMethod) -> CycleState {
        let now = Date()
        let bedAge = daysBetween(zone.bedStarted, now)
        let sinceTopUp = daysBetween(zone.lastTopUp, now)
        let sinceTurn = daysBetween(zone.lastTurn, now)
        let sinceChange = daysBetween(zone.lastChange, now)
        let toTopUp = method.topUpIntervalDays - sinceTopUp
        let toTurn = method.turnIntervalDays - sinceTurn
        let toChange = method.changeIntervalDays - sinceChange
        // Lower-layer composting maturity — only meaningful for deep litter.
        let maturity: Double = method == .deepLitter
            ? min(1.0, Double(bedAge) / Double(max(1, method.changeIntervalDays)))
            : 0
        return CycleState(bedAgeDays: bedAge,
                          sinceTopUpDays: sinceTopUp,
                          sinceTurnDays: sinceTurn,
                          sinceChangeDays: sinceChange,
                          daysToTopUp: toTopUp,
                          daysToTurn: toTurn,
                          daysToChange: toChange,
                          maturityFraction: maturity)
    }

    /// Dry-material volume for a given area and added thickness.
    static func volume(areaM2: Double, thicknessM: Double, material: LitterMaterial) -> VolumeResult {
        let v = max(0, areaM2) * max(0, thicknessM)
        let bags = v / bagVolumeM3
        // Approximate bulk densities (kg/m³).
        let densityKgM3: Double = {
            switch material {
            case .straw: return 60
            case .woodShavings: return 110
            case .hemp: return 100
            case .sand: return 1500
            }
        }()
        return VolumeResult(areaM2: areaM2, thicknessM: thicknessM,
                            volumeM3: v, bags: bags, weightKg: v * densityKgM3)
    }

    static func daysBetween(_ a: Date, _ b: Date) -> Int {
        let cal = Calendar.current
        let comps = cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b))
        return max(0, comps.day ?? 0)
    }

    static func intString(_ v: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v))"
    }
}

// MARK: - Photo storage helper

enum PhotoStore {
    static func docsDir() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    /// Save a JPEG and return its filename (persisted in the model).
    static func save(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.7) else { return nil }
        let name = "ls_\(UUID().uuidString).jpg"
        let url = docsDir().appendingPathComponent(name)
        do { try data.write(to: url, options: .atomic); return name }
        catch { print("photo save error \(error)"); return nil }
    }
    static func load(_ name: String?) -> UIImage? {
        guard let name = name else { return nil }
        let url = docsDir().appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
    static func delete(_ name: String?) {
        guard let name = name else { return }
        try? FileManager.default.removeItem(at: docsDir().appendingPathComponent(name))
    }
}

// MARK: - Persistence + app state

final class AppData: ObservableObject {

    @Published var zones: [Zone] = [] { didSet { persist() } }
    @Published var reminders: [Reminder] = [] { didSet { persist() } }
    @Published var consequences: [ConsequenceLog] = [] { didSet { persist() } }
    @Published var costs: [CostEntry] = [] { didSet { persist() } }
    @Published var events: [Assessment] = [] { didSet { persist() } }   // global history feed

    // Flock / coop setup (drives the risk engine)
    @Published var material: LitterMaterial = .woodShavings { didSet { persist() } }
    @Published var method: LitterMethod = .deepLitter { didSet { persist() } }
    @Published var floorArea: Double = 6.0 { didSet { persist() } }     // m²
    @Published var birds: Int = 6 { didSet { persist() } }
    @Published var ventilation: Ventilation = .moderate { didSet { persist() } }

    // Preferences
    @Published var themeMode: ThemeMode = .dark { didSet { persist() } }
    @Published var unitSystem: UnitSystem = .metric { didSet { persist() } }
    @Published var currency: String = "$" { didSet { persist() } }
    @Published var costPerBag: Double = 8 { didSet { persist() } }
    @Published var attentionThreshold: Double = 33 { didSet { persist() } }
    @Published var dangerThreshold: Double = 66 { didSet { persist() } }
    @Published var notificationsEnabled: Bool = true { didSet { persist() } }

    // Transient
    @Published var selectedZoneID: UUID?

    private var loaded = false
    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("littersense_state.json")
    }()

    init() {
        load()
        loaded = true
        if selectedZoneID == nil { selectedZoneID = zones.first?.id }
    }

    // MARK: Codable snapshot

    private struct Snapshot: Codable {
        var zones: [Zone]
        var reminders: [Reminder]
        var consequences: [ConsequenceLog]
        var costs: [CostEntry]
        var events: [Assessment]
        var material: LitterMaterial
        var method: LitterMethod
        var floorArea: Double
        var birds: Int
        var ventilation: Ventilation
        var themeMode: String
        var unitSystem: UnitSystem
        var currency: String
        var costPerBag: Double
        var attentionThreshold: Double
        var dangerThreshold: Double
        var notificationsEnabled: Bool
    }

    private func persist() {
        guard loaded else { return }
        let snap = Snapshot(zones: zones, reminders: reminders, consequences: consequences,
                            costs: costs, events: events, material: material, method: method,
                            floorArea: floorArea, birds: birds, ventilation: ventilation,
                            themeMode: themeMode.rawValue, unitSystem: unitSystem,
                            currency: currency, costPerBag: costPerBag,
                            attentionThreshold: attentionThreshold, dangerThreshold: dangerThreshold,
                            notificationsEnabled: notificationsEnabled)
        do {
            let data = try JSONEncoder().encode(snap)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("LitterSense persist error: \(error)")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        zones = snap.zones
        reminders = snap.reminders
        consequences = snap.consequences
        costs = snap.costs
        events = snap.events
        material = snap.material
        method = snap.method
        floorArea = snap.floorArea
        birds = snap.birds
        ventilation = snap.ventilation
        themeMode = ThemeMode(rawValue: snap.themeMode) ?? .dark
        unitSystem = snap.unitSystem
        currency = snap.currency
        costPerBag = snap.costPerBag
        attentionThreshold = snap.attentionThreshold
        dangerThreshold = snap.dangerThreshold
        notificationsEnabled = snap.notificationsEnabled
    }

    // MARK: Zone helpers

    var selectedZone: Zone? {
        guard let id = selectedZoneID else { return zones.first }
        return zones.first(where: { $0.id == id }) ?? zones.first
    }

    func index(of id: UUID) -> Int? { zones.firstIndex(where: { $0.id == id }) }

    /// Two-way binding into a specific zone. Writing replaces the element,
    /// which triggers `zones.didSet` → autosave.
    func binding(_ id: UUID) -> Binding<Zone>? {
        guard let idx = index(of: id) else { return nil }
        return Binding(
            get: { self.zones.indices.contains(idx) ? self.zones[idx] : self.zones[0] },
            set: { newValue in
                if self.zones.indices.contains(idx) { self.zones[idx] = newValue }
            }
        )
    }

    @discardableResult
    func addZone(_ zone: Zone) -> Zone {
        var z = zone
        z.dateCreated = Date()
        zones.append(z)
        selectedZoneID = z.id
        return z
    }

    func delete(_ zone: Zone) {
        // Clean up any saved photos.
        for a in zone.history { PhotoStore.delete(a.photoFile) }
        zones.removeAll { $0.id == zone.id }
        if selectedZoneID == zone.id { selectedZoneID = zones.first?.id }
    }

    func update(_ zone: Zone) {
        if let idx = index(of: zone.id) { zones[idx] = zone }
    }

    // MARK: Risk per-zone

    func risk(for zone: Zone) -> RiskBreakdown {
        RiskEngine.risk(for: zone, birds: birds, floorAreaM2: floorArea, ventilation: ventilation)
    }
    func cycle(for zone: Zone) -> CycleState {
        RiskEngine.cycle(for: zone, method: method)
    }
    func action(for zone: Zone) -> LitterAction {
        RiskEngine.action(for: zone, risk: risk(for: zone), ventilation: ventilation)
    }

    /// Worst zone (highest risk index).
    var worstZone: Zone? {
        zones.max(by: { risk(for: $0).index < risk(for: $1).index })
    }
    var overallRiskIndex: Double {
        guard !zones.isEmpty else { return 0 }
        return zones.map { risk(for: $0).index }.max() ?? 0
    }
    var overallRiskLevel: RiskLevel { RiskLevel.from(index: overallRiskIndex) }
    var density: Double { RiskEngine.density(birds: birds, floorAreaM2: floorArea) }

    /// Action of the day across the whole coop = action for the worst zone.
    var actionOfTheDay: LitterAction {
        guard let z = worstZone else { return .topUp }
        return action(for: z)
    }

    // MARK: Logging care events

    /// Append to global feed and (optionally) the zone history.
    func logEvent(_ kind: AssessKind, zone: Zone?, note: String = "") {
        var a = Assessment()
        a.kind = kind
        a.date = Date()
        if let z = zone {
            a.moisture = z.moisture
            a.caking = z.caking
            a.ammoniaSmell = z.ammoniaSmell
            a.note = note.isEmpty ? z.name : "\(z.name) · \(note)"
        } else {
            a.note = note
        }
        events.insert(a, at: 0)
    }

    func recordTopUp(zoneID: UUID) {
        guard let b = binding(zoneID) else { return }
        b.wrappedValue.lastTopUp = Date()
        // A top-up freshens moisture one step.
        if b.wrappedValue.moisture == .wet { b.wrappedValue.moisture = .slightlyDamp }
        else if b.wrappedValue.moisture == .slightlyDamp { b.wrappedValue.moisture = .dry }
        appendZoneHistory(zoneID, kind: .toppedUp)
        logEvent(.toppedUp, zone: b.wrappedValue)
    }
    func recordTurn(zoneID: UUID) {
        guard let b = binding(zoneID) else { return }
        b.wrappedValue.lastTurn = Date()
        b.wrappedValue.caking = .loose      // turning breaks the crust
        appendZoneHistory(zoneID, kind: .turned)
        logEvent(.turned, zone: b.wrappedValue)
    }
    func recordChange(zoneID: UUID) {
        guard let b = binding(zoneID) else { return }
        let now = Date()
        b.wrappedValue.lastChange = now
        b.wrappedValue.lastTopUp = now
        b.wrappedValue.lastTurn = now
        b.wrappedValue.bedStarted = now
        b.wrappedValue.moisture = .dry
        b.wrappedValue.caking = .loose
        b.wrappedValue.ammoniaSmell = false
        b.wrappedValue.layerDepth = b.wrappedValue.material.fullLayerDepth
        appendZoneHistory(zoneID, kind: .changed)
        logEvent(.changed, zone: b.wrappedValue)
    }

    func appendZoneHistory(_ zoneID: UUID, kind: AssessKind, photoFile: String? = nil, note: String = "") {
        guard let b = binding(zoneID) else { return }
        var a = Assessment()
        a.kind = kind
        a.moisture = b.wrappedValue.moisture
        a.caking = b.wrappedValue.caking
        a.ammoniaSmell = b.wrappedValue.ammoniaSmell
        a.photoFile = photoFile
        a.note = note
        b.wrappedValue.history.insert(a, at: 0)
    }

    // MARK: Reminders

    func addReminder(_ r: Reminder) {
        reminders.append(r)
        if notificationsEnabled && r.enabled { NotificationManager.shared.schedule(r) }
    }
    func toggleReminder(_ r: Reminder) {
        guard let idx = reminders.firstIndex(where: { $0.id == r.id }) else { return }
        reminders[idx].enabled.toggle()
        if reminders[idx].enabled && notificationsEnabled {
            NotificationManager.shared.schedule(reminders[idx])
        } else {
            NotificationManager.shared.cancel(reminders[idx].id)
        }
    }
    func deleteReminder(_ r: Reminder) {
        NotificationManager.shared.cancel(r.id)
        reminders.removeAll { $0.id == r.id }
    }

    // MARK: Consequences & costs

    func addConsequence(_ c: ConsequenceLog) { consequences.insert(c, at: 0) }
    func deleteConsequence(_ c: ConsequenceLog) { consequences.removeAll { $0.id == c.id } }
    func toggleResolved(_ c: ConsequenceLog) {
        if let i = consequences.firstIndex(where: { $0.id == c.id }) {
            consequences[i].resolved.toggle()
        }
    }
    func addCost(_ c: CostEntry) { costs.insert(c, at: 0) }
    func deleteCost(_ c: CostEntry) { costs.removeAll { $0.id == c.id } }
    var totalCost: Double { costs.reduce(0) { $0 + $1.total } }

    // MARK: Sample / reset

    func loadSampleData() {
        material = .woodShavings
        method = .deepLitter
        floorArea = 6
        birds = 8
        ventilation = .moderate

        var a = Zone(); a.name = "By drinkers"; a.area = 1.5; a.material = .woodShavings
        a.moisture = .wet; a.caking = .crusting; a.ammoniaSmell = true
        a.lastTopUp = Date().addingTimeInterval(-86400 * 12)
        a.lastTurn = Date().addingTimeInterval(-86400 * 8)
        a.bedStarted = Date().addingTimeInterval(-86400 * 40)

        var b = Zone(); b.name = "Under roost"; b.area = 2.0; b.material = .woodShavings
        b.moisture = .slightlyDamp; b.caking = .caked
        b.lastTopUp = Date().addingTimeInterval(-86400 * 6)
        b.lastTurn = Date().addingTimeInterval(-86400 * 6)
        b.bedStarted = Date().addingTimeInterval(-86400 * 40)

        var c = Zone(); c.name = "Walkway"; c.area = 2.5; c.material = .straw
        c.moisture = .dry; c.caking = .loose
        c.lastTopUp = Date().addingTimeInterval(-86400 * 2)
        c.lastTurn = Date().addingTimeInterval(-86400 * 1)
        c.bedStarted = Date().addingTimeInterval(-86400 * 20)

        addZone(a); addZone(b); addZone(c)

        addReminder(Reminder(type: .checkDrinkers, date: Date().addingTimeInterval(3600 * 6), enabled: true))
        addCost(CostEntry(date: Date().addingTimeInterval(-86400 * 12), isFullChange: false,
                          material: .woodShavings, bags: 2, costPerBag: 8, zoneName: "By drinkers"))
        addConsequence(ConsequenceLog(kind: .respiratory, date: Date().addingTimeInterval(-86400 * 3),
                                      zoneName: "By drinkers", note: "Slight wheeze noticed in the morning"))
        selectedZoneID = a.id
    }

    func resetAll() {
        for z in zones { for a in z.history { PhotoStore.delete(a.photoFile) } }
        NotificationManager.shared.cancelAll()
        zones = []; reminders = []; consequences = []; costs = []; events = []
        selectedZoneID = nil
    }

    /// Pretty-printed JSON for the backup / export option.
    func exportJSON() -> String {
        let snap = Snapshot(zones: zones, reminders: reminders, consequences: consequences,
                            costs: costs, events: events, material: material, method: method,
                            floorArea: floorArea, birds: birds, ventilation: ventilation,
                            themeMode: themeMode.rawValue, unitSystem: unitSystem,
                            currency: currency, costPerBag: costPerBag,
                            attentionThreshold: attentionThreshold, dangerThreshold: dangerThreshold,
                            notificationsEnabled: notificationsEnabled)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        if let d = try? enc.encode(snap), let s = String(data: d, encoding: .utf8) { return s }
        return "{}"
    }
}

// MARK: - Notifications

final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    @Published var authorized = false

    private init() { refreshStatus() }

    func refreshStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.authorized = settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional
            }
        }
    }

    func requestAuthorization(_ completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            DispatchQueue.main.async {
                self.authorized = granted
                completion?(granted)
            }
        }
    }

    func schedule(_ reminder: Reminder) {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "LitterSense · \(reminder.type.label)"
        content.body = reminder.note.isEmpty ? reminder.type.detail : reminder.note
        content.sound = .default

        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
        if reminder.date <= Date() {
            comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute],
                                                    from: Date().addingTimeInterval(60))
        }
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: reminder.id.uuidString, content: content, trigger: trigger)
        center.add(request) { _ in }
    }

    func cancel(_ id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }

    func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}
