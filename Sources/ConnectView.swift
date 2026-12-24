import SwiftUI

@main
struct ACEConsoleApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ConnectView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
        }
    }
}

struct ConnectView: View {
    @EnvironmentObject var model: AppModel
    @FocusState private var focus: Bool

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    manualCard
                    scanCard
                    if !model.found.isEmpty { foundCard }
                    if !model.recents.isEmpty { recentCard }
                    tipCard
                }
                .padding(18)
            }
            .background(Color(red: 0.055, green: 0.067, blue: 0.086).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("ACE 调试台 · 遥控端")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
        }
        .navigationViewStyle(.stack)
        .fullScreenCover(item: $model.active) { t in
            ConsoleScreen(target: t) { model.close() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ACE 仪表调试台")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.white)
            Text("iPhone 只做遥控：画面和操作都来自后端")
                .font(.system(size: 13))
                .foregroundColor(Color(white: 0.6))
        }
    }

    private var manualCard: some View {
        card {
            VStack(alignment: .leading, spacing: 12) {
                Text("后端地址")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(white: 0.75))

                HStack(spacing: 10) {
                    TextField("192.168.1.20", text: $model.host)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .focused($focus)
                        .padding(12)
                        .background(Color(white: 0.12))
                        .cornerRadius(10)
                        .foregroundColor(.white)

                    TextField("8766", text: $model.portText)
                        .keyboardType(.numberPad)
                        .frame(width: 76)
                        .multilineTextAlignment(.center)
                        .padding(12)
                        .background(Color(white: 0.12))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                }

                Button {
                    focus = false
                    model.connectTyped()
                } label: {
                    Text("连接")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.21, green: 0.82, blue: 0.88))
                        .foregroundColor(Color(red: 0.03, green: 0.07, blue: 0.09))
                        .cornerRadius(12)
                }
            }
        }
    }

    private var scanCard: some View {
        card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("同网段扫描")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(white: 0.75))
                    Spacer()
                    Button(model.scanning ? "停止" : "开始扫描") {
                        focus = false
                        if model.scanning { model.cancelScan() } else { model.startScan() }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(red: 0.21, green: 0.82, blue: 0.88))
                }

                if model.scanning {
                    ProgressView(value: model.scanProgress)
                        .progressViewStyle(.linear)
                        .tint(Color(red: 0.21, green: 0.82, blue: 0.88))
                }

                if let m = model.message {
                    Text(m)
                        .font(.system(size: 12))
                        .foregroundColor(Color(white: 0.6))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var foundCard: some View {
        card {
            VStack(alignment: .leading, spacing: 0) {
                Text("发现的后端")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(white: 0.75))
                    .padding(.bottom, 8)

                ForEach(model.found) { t in
                    Button {
                        model.open(t)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.host + ":" + String(t.port))
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.white)
                                Text("点一下进入调试台")
                                    .font(.system(size: 11))
                                    .foregroundColor(Color(white: 0.5))
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(Color(white: 0.35))
                        }
                        .padding(.vertical, 9)
                    }
                }
            }
        }
    }

    private var recentCard: some View {
        card {
            VStack(alignment: .leading, spacing: 0) {
                Text("最近连接")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(white: 0.75))
                    .padding(.bottom, 8)

                ForEach(model.recents) { t in
                    HStack {
                        Button {
                            model.open(t)
                        } label: {
                            Text(t.host + ":" + String(t.port))
                                .font(.system(size: 15))
                                .foregroundColor(.white)
                        }
                        Spacer()
                        Button {
                            model.forget(t)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13))
                                .foregroundColor(Color(white: 0.4))
                        }
                    }
                    .padding(.vertical, 9)
                }
            }
        }
    }

    private var tipCard: some View {
        card {
            VStack(alignment: .leading, spacing: 8) {
                Text("连不上先看这三条")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color(red: 0.94, green: 0.71, blue: 0.16))
                Text("1. 后端必须用 --host 0.0.0.0 启动，只绑 127.0.0.1 的话手机连不进来")
                Text("2. 手机和后端要在同一个 Wi-Fi，且没开 AP 隔离")
                Text("3. 首次打开要在系统弹窗里允许「本地网络」")
            }
            .font(.system(size: 12))
            .foregroundColor(Color(white: 0.62))
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.086, green: 0.106, blue: 0.133))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color(white: 0.18), lineWidth: 1)
            )
    }
}
