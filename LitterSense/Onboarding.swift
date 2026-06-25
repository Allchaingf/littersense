//
//  Onboarding.swift
//  LitterSense
//
//  Splash (LaunchView) + the 4-screen interactive onboarding.
//  Every looping animation is driven by @State flags and reset on
//  .onDisappear so nothing leaks into the main app.
//

import SwiftUI

// MARK: - Shared litter scene (drifting dust motes over a litter bed)

/// A warm coop-floor scene: a litter bed that "fluffs" + rising dust motes.
/// Used by the splash and onboarding.
struct LitterScene: View {
    var fluff: Double            // 0…1 how turned / fluffed the bed looks
    var moisture: Double         // 0…1 wet darkening
    var animate: Bool

    @State private var rise = false
    @State private var sway = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                // Floor shell
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(AppColor.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(AppColor.border, lineWidth: 2)
                    )
                    .frame(width: w * 0.82, height: h * 0.66)

                // Litter bed at the bottom — darker when wetter
                LitterBed(fluff: fluff)
                    .fill(LinearGradient(
                        gradient: Gradient(colors: [
                            AppColor.primaryGlow.opacity(0.9 - moisture * 0.4),
                            AppColor.primary.opacity(0.95),
                            AppColor.secondary.opacity(0.8 + moisture * 0.2)
                        ]),
                        startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.78, height: h * 0.30)
                    .offset(y: h * 0.16)
                    .scaleEffect(y: sway ? 1.04 : 0.98, anchor: .bottom)

                // Wet patch hint
                if moisture > 0.4 {
                    Ellipse()
                        .fill(AppColor.signal.opacity(0.35))
                        .frame(width: w * 0.22, height: h * 0.07)
                        .offset(x: -w * 0.18, y: h * 0.20)
                        .blur(radius: 4)
                }

                // Rising dust motes
                ForEach(0..<8) { i in
                    Circle()
                        .fill(AppColor.primaryGlow.opacity(0.5))
                        .frame(width: CGFloat(3 + (i % 3) * 2), height: CGFloat(3 + (i % 3) * 2))
                        .offset(x: CGFloat((i - 4)) * w * 0.07 + (sway ? 6 : -6),
                                y: rise ? -h * 0.18 - CGFloat(i % 4) * 10 : h * 0.18)
                        .opacity(rise ? 0 : 0.8)
                }

                // Little hen glyph standing on the bed
                Image(systemName: "hare.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(AppColor.secondary)
                    .offset(x: w * 0.12, y: h * 0.04)
                    .opacity(0.9)
            }
            .frame(width: w, height: h)
        }
        .onAppear {
            guard animate else { return }
            withAnimation(.easeOut(duration: 2.0).repeatForever(autoreverses: false)) { rise = true }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { sway = true }
        }
        .onDisappear {
            rise = false
            sway = false
        }
    }
}

/// A bumpy litter surface; more "fluff" → taller bumps.
struct LitterBed: Shape {
    var fluff: Double
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let bumps = 7
        let amp = rect.height * 0.18 * CGFloat(0.4 + fluff)
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + amp))
        for i in 0...bumps {
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(bumps)
            let y = rect.minY + amp + (i % 2 == 0 ? -amp : amp) * 0.6
            let cx = x - rect.width / CGFloat(bumps) / 2
            p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: rect.minY))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Splash

struct LaunchView: View {
    var onComplete: () -> Void

    @State private var isVisible = true
    @State private var bgShift = false
    @State private var sceneIn = false
    @State private var fluff = 0.2
    @State private var moisture = 0.6
    @State private var logoIn = false
    @State private var barFraction: CGFloat = 0.05
    @State private var exiting = false

    @State private var elapsed = 0.0
    @State private var timer: Timer?

    var body: some View {
        ZStack {
            // Layer 1 — shifting warm background + glow
            AppGradient.splash.edgesIgnoringSafeArea(.all)
            Circle()
                .fill(AppColor.primaryGlow.opacity(0.30))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: bgShift ? 130 : -130, y: bgShift ? -190 : -120)
            Circle()
                .fill(AppColor.signalGlow.opacity(0.18))
                .frame(width: 200, height: 200)
                .blur(radius: 60)
                .offset(x: bgShift ? -120 : 120, y: bgShift ? 220 : 160)

            VStack(spacing: 26) {
                // Layer 2 — litter bed scene that fluffs + dust rises
                LitterScene(fluff: fluff, moisture: moisture, animate: true)
                    .frame(width: 240, height: 210)
                    .opacity(sceneIn ? 1 : 0)
                    .scaleEffect(sceneIn ? 1 : 0.8)

                // Risk mini-bar that settles from high to safe
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.backgroundDeep).frame(width: 210, height: 12)
                    Capsule()
                        .fill(AppGradient.riskScale)
                        .frame(width: 210 * barFraction, height: 12)
                }
                .opacity(sceneIn ? 1 : 0)

                // Layer 3 — logo + title
                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(AppGradient.primary)
                            .frame(width: 78, height: 78)
                            .shadow(color: AppColor.primary.opacity(0.45), radius: 18, x: 0, y: 8)
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundColor(AppColor.onPrimary)
                    }
                    Text("Litter Sense")
                        .font(.system(size: 31, weight: .heavy, design: .rounded))
                        .foregroundColor(AppColor.textHeading)
                    Text("Dry litter, healthy flock.")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(AppColor.textSecondary)
                }
                .opacity(logoIn ? 1 : 0)
                .scaleEffect(logoIn ? 1 : 0.7)
            }
            .scaleEffect(exiting ? 1.25 : 1)
            .opacity(exiting ? 0 : 1)
        }
        .onAppear(perform: start)
        .onDisappear(perform: stop)
    }

    private func start() {
        isVisible = true
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { bgShift = true }

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { t in
            guard isVisible else { t.invalidate(); return }
            elapsed += 0.1

            if elapsed >= 0.2, !sceneIn {                  // bg 0–0.6 region
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { sceneIn = true }
            }
            if elapsed >= 0.6, fluff < 0.9 {               // litter fluffs / dries
                withAnimation(.easeInOut(duration: 0.9)) {
                    fluff = 1.0
                    moisture = 0.15
                    barFraction = 0.78
                }
            }
            if elapsed >= 1.2 {                             // risk settles to safe
                withAnimation(.easeInOut(duration: 0.8)) {
                    barFraction = 0.25
                }
            }
            if elapsed >= 1.4, !logoIn {                    // logo entrance 1.4–2.2
                withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { logoIn = true }
            }
            if elapsed >= 2.2, !exiting {                   // designed exit 2.2–2.5
                withAnimation(.easeIn(duration: 0.4)) { exiting = true }
            }
            if elapsed >= 2.65 {
                t.invalidate()
                onComplete()
            }
        }
    }

    private func stop() {
        isVisible = false
        timer?.invalidate()
        timer = nil
        bgShift = false
        fluff = 0.2
        moisture = 0.6
        logoIn = false
        exiting = false
        sceneIn = false
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    @EnvironmentObject var data: AppData
    var onFinish: () -> Void

    @State private var page = 0

    // Collected answers (persist into AppData on finish; drive the engine)
    @State private var material: LitterMaterial = .woodShavings
    @State private var method: LitterMethod = .deepLitter
    @State private var area: Double = 6
    @State private var birds: Int = 6
    @State private var ventilation: Ventilation = .moderate

    // Interactive state
    @State private var burst = false            // O1 tap fluff burst
    @State private var rakePos: CGFloat = 0.5   // O2 drag rake
    @State private var densityPulse = false     // O3 stepper pulse
    @State private var ventCycle = false        // O4 long-press cycle pulse

    private let totalPages = 4

    private var density: Double { RiskEngine.density(birds: birds, floorAreaM2: area) }

    var body: some View {
        ZStack {
            ScreenBackground()

            VStack(spacing: 0) {
                HStack {
                    DotIndicator(count: totalPages, index: page)
                    Spacer()
                    Button(action: finish) {
                        Text("Skip")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(AppColor.textSecondary)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)

                TabView(selection: $page) {
                    screen1.tag(0)
                    screen2.tag(1)
                    screen3.tag(2)
                    screen4.tag(3)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .animation(.easeInOut, value: page)

                HStack(spacing: 12) {
                    if page > 0 {
                        AppButton(title: "Back", icon: "chevron.left", kind: .ghost, fill: false) {
                            withAnimation { page -= 1 }
                        }
                    }
                    AppButton(title: nextTitle, icon: page == totalPages - 1 ? "checkmark" : "arrow.right",
                              kind: .signal) {
                        advance()
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
            }
        }
    }

    private var nextTitle: String {
        switch page {
        case 0: return "Set Litter"
        case 1: return "Set Method"
        case 2: return "Set Stocking"
        default: return "Start Sensing"
        }
    }

    private func advance() {
        if page < totalPages - 1 {
            withAnimation { page += 1 }
        } else {
            finish()
        }
    }

    private func finish() {
        data.material = material
        data.method = method
        data.floorArea = area
        data.birds = birds
        data.ventilation = ventilation
        Haptics.success()
        onFinish()
    }

    // MARK: O1 — Litter Material (TAP → fluff burst)

    private var screen1: some View {
        OnboardPage(
            tag: "Bedding",
            title: "Litter Material",
            caption: "Pick the bedding — it sets absorbency and care rules.",
            scene: AnyView(
                ZStack {
                    LitterScene(fluff: burst ? 1 : 0.4, moisture: 0.2, animate: true)
                        .frame(height: 190)
                    // tap fluff burst — particles fly up
                    ForEach(0..<10) { i in
                        Circle()
                            .fill(AppColor.primaryGlow)
                            .frame(width: 6, height: 6)
                            .offset(x: burst ? CGFloat(cos(Double(i) / 10 * .pi * 2)) * 95 : 0,
                                    y: burst ? CGFloat(sin(Double(i) / 10 * .pi * 2)) * 70 - 20 : 0)
                            .opacity(burst ? 0 : 0.9)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { triggerBurst() }
            )
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Tap the bed to fluff it, then choose your material.")
                    .font(AppFont.body(13)).foregroundColor(AppColor.textSecondary)
                ChipPicker(title: "Material", items: LitterMaterial.allCases, selection: $material,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.primary)
                InfoBanner(text: material.careNote, color: AppColor.primary, icon: material.icon)
                ValueRow(label: "Absorbency", value: "\(Int(material.absorbency * 100))%",
                         color: AppColor.tertiary, strong: true)
            }
        }
    }

    private func triggerBurst() {
        Haptics.tap()
        burst = false
        withAnimation(.easeOut(duration: 0.7)) { burst = true }
    }

    // MARK: O2 — Method (DRAG a rake across the litter)

    private var screen2: some View {
        OnboardPage(
            tag: "Maintenance",
            title: "Method",
            caption: "How you keep it clean sets the cycle.",
            scene: AnyView(
                LitterScene(fluff: Double(rakePos), moisture: 0.2, animate: true)
                    .frame(height: 170)
            )
        ) {
            VStack(alignment: .leading, spacing: 14) {
                FieldLabel("Drag the rake to choose")
                RakePicker(method: $method, pos: $rakePos)
                InfoBanner(text: method.detail, color: AppColor.secondary, icon: method.icon)
                HStack(spacing: 12) {
                    StatPill(title: "Top-up", value: "\(method.topUpIntervalDays)d",
                             color: AppColor.primary, icon: "plus")
                    StatPill(title: "Turn", value: "\(method.turnIntervalDays)d",
                             color: AppColor.secondary, icon: "arrow.up.arrow.down")
                    StatPill(title: "Change", value: "\(method.changeIntervalDays)d",
                             color: AppColor.error, icon: "arrow.triangle.2.circlepath")
                }
            }
        }
    }

    // MARK: O3 — Stocking (stepper-driven live density readout)

    private var screen3: some View {
        OnboardPage(
            tag: "Flock",
            title: "Stocking",
            caption: "Floor area and bird count give the density that drives risk.",
            scene: AnyView(
                ZStack {
                    LitterScene(fluff: 0.6, moisture: min(0.8, density / 8), animate: true)
                        .frame(height: 170)
                    Text(String(format: "%.1f", density))
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundColor(densityColor)
                        .scaleEffect(densityPulse ? 1.12 : 1.0)
                        .shadow(color: densityColor.opacity(0.4), radius: 8)
                }
            )
        ) {
            VStack(alignment: .leading, spacing: 14) {
                NumberField(title: "Floor area", value: $area, suffix: "m²", icon: "square.dashed")
                CounterRow(title: "Birds", subtitle: "in the coop", icon: "hare.fill",
                           value: $birds, range: 1...60, accent: AppColor.primary)
                HStack {
                    Text("Density").font(AppFont.cardTitle).foregroundColor(AppColor.textHeading)
                    Spacer()
                    Text(String(format: "%.1f birds/m²", density))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(densityColor)
                }
                InfoBanner(text: densityNote, color: densityColor, icon: "hare.fill")
            }
            .onChange(of: birds) { _ in pulseDensity() }
            .onChange(of: area) { _ in pulseDensity() }
        }
    }

    private func pulseDensity() {
        densityPulse = true
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { densityPulse = false }
    }
    private var densityColor: Color {
        if density > 5 { return AppColor.error }
        if density > 3 { return AppColor.warn }
        return AppColor.tertiary
    }
    private var densityNote: String {
        if density > 5 { return "Crowded — moisture and ammonia build fast." }
        if density > 3 { return "A bit tight — keep on top of damp spots." }
        return "Comfortable stocking density."
    }

    // MARK: O4 — Ventilation (LONG-PRESS to cycle the dial)

    private var screen4: some View {
        OnboardPage(
            tag: "Airflow",
            title: "Ventilation",
            caption: "Airflow is the ammonia multiplier — long-press to cycle.",
            scene: AnyView(
                ZStack {
                    LitterScene(fluff: 0.5, moisture: ventilation == .poor ? 0.7 : 0.2, animate: true)
                        .frame(height: 150)
                    VentDial(ventilation: ventilation, pulse: ventCycle)
                        .frame(width: 120, height: 120)
                }
            )
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Long-press the card to cycle Good → Moderate → Poor.")
                    .font(AppFont.body(13)).foregroundColor(AppColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onLongPressGesture { cycleVent() }
                ChipPicker(title: "Ventilation", items: Ventilation.allCases, selection: $ventilation,
                           label: { $0.label }, icon: { $0.icon }, accent: AppColor.tertiary)
                InfoBanner(text: ventilation.note, color: AppColor.tertiary, icon: "wind")
                ValueRow(label: "Ammonia multiplier",
                         value: String(format: "× %.1f", ventilation.multiplier),
                         color: ventilation == .poor ? AppColor.error : AppColor.tertiary, strong: true)
                Text("All settings stay on this device. You can change them in Settings anytime.")
                    .font(AppFont.caption).foregroundColor(AppColor.textInactive)
            }
        }
    }

    private func cycleVent() {
        Haptics.success()
        ventCycle = true
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
            switch ventilation {
            case .good: ventilation = .moderate
            case .moderate: ventilation = .poor
            case .poor: ventilation = .good
            }
            ventCycle = false
        }
    }
}

// MARK: - Onboarding building blocks

private struct OnboardPage<Content: View>: View {
    let tag: String
    let title: String
    let caption: String
    let scene: AnyView
    let content: Content

    init(tag: String, title: String, caption: String, scene: AnyView, @ViewBuilder content: () -> Content) {
        self.tag = tag
        self.title = title
        self.caption = caption
        self.scene = scene
        self.content = content()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                scene
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)

                VStack(alignment: .leading, spacing: 6) {
                    Text(tag.uppercased())
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(1).foregroundColor(AppColor.signal)
                    Text(title)
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundColor(AppColor.textHeading)
                    Text(caption)
                        .font(AppFont.body(14)).foregroundColor(AppColor.textSecondary)
                }

                Card { content }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
    }
}

private struct DotIndicator: View {
    let count: Int
    let index: Int
    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == index ? AppColor.signal : AppColor.border)
                    .frame(width: i == index ? 22 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: index)
            }
        }
    }
}

/// O2's draggable rake — horizontal drag selects the method.
private struct RakePicker: View {
    @Binding var method: LitterMethod
    @Binding var pos: CGFloat

    private let methods = LitterMethod.allCases

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let frac = CGFloat(methods.firstIndex(of: method) ?? 0) / CGFloat(max(1, methods.count - 1))
            ZStack(alignment: .leading) {
                Capsule().fill(AppColor.backgroundDeep).frame(height: 16)
                Capsule().fill(AppGradient.primary).frame(width: max(20, w * frac), height: 16)
                // Tick labels
                HStack {
                    ForEach(methods) { m in
                        Text(m.label)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(m == method ? AppColor.primary : AppColor.textInactive)
                            .frame(maxWidth: .infinity)
                    }
                }
                .offset(y: 26)
                // Knob
                Image(systemName: "leaf.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(AppColor.onPrimary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(AppColor.primary))
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .shadow(color: AppColor.primary.opacity(0.4), radius: 6, x: 0, y: 3)
                    .offset(x: max(0, min(w - 34, w * frac - 17)))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let f = max(0, min(1, v.location.x / w))
                        pos = f
                        let idx = Int((f * CGFloat(methods.count - 1)).rounded())
                        let m = methods[min(methods.count - 1, max(0, idx))]
                        if m != method { Haptics.tap(); method = m }
                    }
            )
        }
        .frame(height: 50)
    }
}

/// O4's ventilation dial — arc fills more with worse airflow.
private struct VentDial: View {
    let ventilation: Ventilation
    let pulse: Bool

    private var fill: CGFloat {
        switch ventilation {
        case .good: return 0.3
        case .moderate: return 0.6
        case .poor: return 0.95
        }
    }
    private var color: Color {
        switch ventilation {
        case .good: return AppColor.tertiary
        case .moderate: return AppColor.warn
        case .poor: return AppColor.error
        }
    }

    var body: some View {
        ZStack {
            Circle().stroke(AppColor.backgroundDeep, lineWidth: 12)
            Circle()
                .trim(from: 0, to: fill)
                .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.5, dampingFraction: 0.7), value: fill)
            VStack(spacing: 2) {
                Image(systemName: "wind").font(.system(size: 22, weight: .bold)).foregroundColor(color)
                Text(ventilation.label)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(color)
            }
            .scaleEffect(pulse ? 1.15 : 1.0)
        }
        .background(Circle().fill(AppColor.card))
    }
}
