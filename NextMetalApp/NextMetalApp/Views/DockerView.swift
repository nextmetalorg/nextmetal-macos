//
//  DockerView.swift
//  NextMetalApp
//

import SwiftUI
import Combine

// ───────────────────────── Layout constants ─────────────────────────
private enum Layout {
    static let pad   = UI.outerPad
    static let gap   = UI.rowGap
    static let grid  = UI.hexGrid
    static let honeycombSpacing = UI.honeyGap
    static let consoleWidth  = UI.consoleW
    static let consoleHeight = UI.consoleH
    static let buttonHeight  = UI.buttonH
    static let minWidth  = UI.minWidth
    static let minHeight = UI.minHeight
}

// ───────────────────────── Geometry helpers ─────────────────────────
private struct Hexagon: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move  (to: .init(x: 0.25*r.w, y: 0))
            p.addLine(to: .init(x: 0.75*r.w, y: 0))
            p.addLine(to: .init(x: r.w,     y: 0.5*r.h))
            p.addLine(to: .init(x: 0.75*r.w, y: r.h))
            p.addLine(to: .init(x: 0.25*r.w, y: r.h))
            p.addLine(to: .init(x: 0,       y: 0.5*r.h))
            p.closeSubpath()
        }
    }
}
private extension CGRect { var w: CGFloat { width };  var h: CGFloat { height } }

// ───────────────────────── tiny visuals ─────────────────────────────
private struct StatusDots: View {
    let tint: Color
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(tint == .white  ? .white  : .white.opacity(0.3))
            Circle().fill(tint == .blue   ? .blue   : .white.opacity(0.3))
            Circle().fill(tint == .yellow ? .yellow : .white.opacity(0.3))
        }
        .frame(width: 18, height: 6)
    }
}

private struct Blink: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .opacity(active ? 0.25 : 1)
            .animation(.easeInOut(duration: 0.6).repeatForever(),
                       value: active)
    }
}

// ───────────────────────── reusable inner‑glow ─────────────────────
struct InnerGlow<S: Shape>: View {
    let shape : S
    let color : Color
    let thick : CGFloat

    @State private var pulse = false

    var body: some View {
        GeometryReader { _ in
            shape
                .stroke(color, lineWidth: thick)
                .blur(radius: 10)
                .mask(
                    shape
                        .fill(.white)
                        .scaleEffect(0.9)       // shrink mask so glow sits *inside*
                )
                .opacity(pulse ? 0.25 : 0.6)
                .scaleEffect(pulse ? 1.04 : 1)
                .animation(.easeInOut(duration: 0.8)
                            .repeatForever(autoreverses: true),
                           value: pulse)
                .onAppear { pulse = true }
        }
        .allowsHitTesting(false)
    }
}

extension InnerGlow where S == Hexagon {
    init(color: Color, thick: CGFloat = 4) {
        self.init(shape: Hexagon(), color: color, thick: thick)
    }
}

extension InnerGlow where S == Circle {
    init(circleColor color: Color, thick: CGFloat = 4) {
        self.init(shape: Circle(), color: color, thick: thick)
    }
}

// ───────────────────────── hex button style  ───────────────────────
private struct HexButtonStyle: ButtonStyle {
    let state: ImageState
    let disabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 28)
            .padding(.vertical,   28)
            .font(Orbitron.mono(size: 14))
            .foregroundColor(disabled ? Color.gray.opacity(0.6) : state.tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Hexagon())
            .background(Hexagon().fill(disabled ? Color.gray.opacity(0.2) : Color.clear))
            .overlay(Hexagon().stroke(disabled ? Color.gray.opacity(0.6) : .white.opacity(0.7), lineWidth: 3))

            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .overlay(glowOverlay)
    }

    @ViewBuilder private var glowOverlay: some View {
        switch state {
        case .running:
            InnerGlow(shape: Hexagon(), color: .yellow, thick: 8)
        case .downloading:
            InnerGlow(shape: Hexagon(), color: .blue,   thick: 8)
        default:
            EmptyView()
        }
    }
}

// ───────────────────────── Single hex‑tile ──────────────────────────
private struct ImageTile: View {
    let img : DockerImage
    let idx : Int
    @ObservedObject var vm: DockerViewModel
    @Binding var logs: String

    @State private var hover = false
    private var yShift: CGFloat {
        idx % 3 == 1 ? Layout.honeycombSpacing + Layout.buttonHeight * 0.25 : 0
    }

    var body: some View {
        let state = vm.state[img.name] ?? .remote
        let disabled = img.status == 2

        VStack(spacing: 6) {
            Button {
                Task {
                    let cmd = vm.command(for: img)
                    vm.tapped(name: img.name)
                    if !cmd.isEmpty { logs += "$ \(cmd)\n" }
                }
            } label: {
                VStack(spacing: 6) {
                    StatusDots(tint: disabled ? Color.gray.opacity(0.6) : state.tint)

                    Text(img.name.uppercased())
                    statusLabel(for: state)
                }
                .padding(.top, 6)
            }
            .buttonStyle(HexButtonStyle(state: state, disabled: disabled))
            .disabled(disabled)
            .frame(height: Layout.buttonHeight)

            Text(img.description)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .frame(height: 18)
                .opacity(hover && !img.description.isEmpty ? 1 : 0)
        }
        .onHover { hover = $0 }
        .offset(y: yShift)
    }

    @ViewBuilder private func statusLabel(for state: ImageState) -> some View {
        switch state {
        case .downloading:
            Text("DOWNLOADING")
                .font(.caption2)
                .modifier(Blink(active: true))
        default:
            Text(vm.statusLabel(for: img.name))
                .font(.caption2)
        }
    }
}

// ───────────────────────── Log console ──────────────────────────────
private struct ConsoleView: View {
    let logs: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Console")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)

            Divider()
                .overlay(.white.opacity(0.15))

            ScrollView {
                Text(logs)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
        }
        .background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(.white.opacity(0.4), lineWidth: 1)
        )
    }
}

// ───────────────────────── Left profile panel ───────────────────────
private struct ProfilePanel: View {
    @ObservedObject var profile: ProfileViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.gap) {
            pointsBadge
            userSection
        }
        .frame(width: 160, alignment: .topLeading)
    }

    private var pointsBadge: some View {
        ZStack {
            Circle()
                .strokeBorder(.cyan, lineWidth: 4)
                .background(Circle().fill(Color.cyan.opacity(0.15)))
                .frame(width: 140, height: 140)

            if profile.isLoading {
                ProgressView().progressViewStyle(.circular)
            } else {
                Text("\(profile.totalPoints)")
                    .font(Orbitron.mono(size: 36, weight: .bold))
                    .foregroundColor(.cyan)
            }
        }
        .accessibilityLabel(Text("Total points"))
        .overlay(InnerGlow(shape: Circle(), color: .cyan, thick: 8))
    }

    private var userSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            field("Nickname", profile.nickname)
            field("E‑mail",   profile.email)
            if let err = profile.errorMessage {
                Text(err).font(.caption2).foregroundColor(.cyberRed)
            }
        }
    }

    @ViewBuilder private func field(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased()).font(.caption).opacity(0.6)
            Text(value).font(Orbitron.mono(size: 14))
        }
    }
}

// ───────────────────────── Header bar  ──────────────────────────────
private struct DockerHeader: View {
    @EnvironmentObject private var auth: AuthViewModel
    @ObservedObject var vm: DockerViewModel
    @ObservedObject var updater: UpdateViewModel
    @ObservedObject var profile: ProfileViewModel

    var body: some View {
        HStack(spacing: Layout.gap) {
            Text("NEXTMETAL.NODE")
                .font(Orbitron.mono(size: 16, weight: .semibold))
                .foregroundColor(.cyberYellow)
                .neon()

            Text("v\(updater.currentVersion)")
                .font(Orbitron.mono(size: 12))
                .foregroundColor(.cyberCyan)

            if updater.isUpdateAvailable {
                Text("UPDATE \(updater.latestVersion)")
                    .font(Orbitron.mono(size: 12))
                    .foregroundColor(.cyberRed)
                if updater.isDownloading {
                    ProgressView().scaleEffect(0.5)
                } else {
                    Button("UPDATE") {
                        Task { await updater.downloadAndInstall() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                Text("LATEST")
                    .font(Orbitron.mono(size: 12))
                    .foregroundColor(.cyberCyan)
            }

            Spacer()

            Button("↻ REFRESH") { Task { await vm.refreshCatalogue() } }
                .buttonStyle(.borderedProminent)
            Button("LOGOUT") {
                Task {
                    await DockerEngine.stopAllNextMetal()
                    auth.logout()
                    profile.logout()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.bottom, Layout.gap)
    }
}

// ───────────────────────── Main Docker view  ────────────────────────
struct DockerView: View {
    @StateObject private var vm   = DockerViewModel()
    @StateObject private var profile = ProfileViewModel()
    @StateObject private var updater = UpdateViewModel()
    @State        private var log = ""

    private let timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()
    private let profileTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.gap) {
            DockerHeader(vm: vm, updater: updater, profile: profile)

            HStack(alignment: .top, spacing: Layout.gap) {
                ProfilePanel(profile: profile)

                ScrollView(.vertical, showsIndicators: false) {
                    catalogueGrid
                        .padding(.bottom, Layout.consoleHeight + Layout.pad)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.horizontal, Layout.pad)
        .padding(.top, Layout.pad)
        .foregroundStyle(.white.opacity(0.9))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environmentObject(vm)
        .safeAreaInset(edge: .bottom) {
            ConsoleView(logs: log)
                .frame(height: Layout.consoleHeight)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Layout.pad)
        }
        .task {
            vm.startWatching()
            await vm.refreshCatalogue()
            await profile.refresh()
            await updater.checkForUpdates()
        }
        .onReceive(timer) { _ in Task { await vm.refreshCatalogue() } }
        .onReceive(profileTimer) { _ in Task { await profile.refresh() } }
        .onDisappear { vm.stopWatching() }
    }

    private var catalogueGrid: some View {
        LazyVGrid(columns: Layout.grid, spacing: Layout.honeycombSpacing) {
            ForEach(Array(vm.sortedImages.enumerated()), id: \.element.id) { idx, img in
                ImageTile(img: img, idx: idx, vm: vm, logs: $log)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

