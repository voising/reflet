import SwiftUI

/// Everything drawn above the picture: the corner control, plus a message if there's no picture.
struct OverlayView: View {
    let model: MirrorModel

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
            StatusMessage(status: model.status)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            DelayControl(model: model)
                .padding(24)
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}

struct DelayControl: View {
    let model: MirrorModel

    var body: some View {
        ZStack(alignment: .trailing) {
            resting.opacity(model.showsControl ? 0 : 1)
            controls
                .opacity(model.showsControl ? 1 : 0)
                .scaleEffect(model.showsControl ? 1 : 0.94, anchor: .bottomTrailing)
        }
        .onHover { model.isHovering = $0 }
        .animation(.smooth(duration: 0.35), value: model.showsControl)
        .animation(.snappy(duration: 0.25), value: model.delay)
        .animation(.snappy(duration: 0.25), value: model.waiting)
    }

    /// Live leaves the picture untouched; a delay leaves a faint reminder.
    private var resting: some View {
        Text(model.delay == 0 ? "" : "\(model.delay) s")
            .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
            .foregroundStyle(.white.opacity(0.5))
            .shadow(color: .black.opacity(0.6), radius: 3)
            .padding(.trailing, 6)
            .accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            step("minus", label: "Less delay", by: -1, enabled: model.delay > 0)
            Button(action: model.toggleLive) {
                HStack(spacing: 6) {
                    Text(model.delay == 0 ? "Live" : "\(model.delay) s")
                        .foregroundStyle(.white)
                        .contentTransition(.numericText(value: Double(model.delay)))
                    if let waiting = model.waiting {
                        Text("in \(waiting)")
                            .foregroundStyle(.white.opacity(0.55))
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
                .font(.system(size: 14, weight: .medium, design: .rounded).monospacedDigit())
                .frame(minWidth: 48, minHeight: 36)
                .contentShape(.rect)
            }
            .help("Switch between live and delayed (Space)")
            .accessibilityLabel(model.delay == 0 ? "Live" : "Delayed by \(model.delay) seconds")
            step("plus", label: "More delay", by: 1, enabled: model.delay < MirrorModel.maxDelay)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .background(.black.opacity(0.45), in: .capsule)
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
    }

    private func step(_ symbol: String, label: String, by amount: Int, enabled: Bool) -> some View {
        Button { model.setDelay(model.delay + amount) } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(enabled ? 0.85 : 0.25))
                .frame(width: 38, height: 36)
                .contentShape(.rect)
        }
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

private struct StatusMessage: View {
    let status: Camera.Status

    var body: some View {
        switch status {
        case .starting, .running:
            EmptyView()
        case .noCamera:
            message("No camera available", "Connect a camera, or choose one in the Camera menu.")
        case .denied:
            VStack(spacing: 18) {
                message("Camera access is off", "Allow Reflet in System Settings, then reopen it.")
                Button("Open Settings") {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                }
            }
        }
    }

    private func message(_ title: String, _ detail: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.system(size: 20, weight: .medium, design: .rounded)).foregroundStyle(.white)
            Text(detail).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
        }
    }
}
