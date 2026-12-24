import SwiftUI
import WebKit

final class WebState: ObservableObject {
    @Published var error: String? = nil
    @Published var loading: Bool = true
    var reload: (() -> Void)? = nil
}

struct ConsoleScreen: View {
    let target: Target
    let onClose: () -> Void

    @StateObject private var state = WebState()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                bar
                ZStack(alignment: .top) {
                    ConsoleWebView(target: target, state: state)

                    if let err = state.error {
                        errorOverlay(err)
                    }
                    if state.loading && state.error == nil {
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(Color(red: 0.21, green: 0.82, blue: 0.88))
                    }
                }
            }
        }
    }

    private var bar: some View {
        HStack(spacing: 12) {
            Button {
                onClose()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("退出")
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Color(red: 0.21, green: 0.82, blue: 0.88))
            }

            Spacer()

            VStack(spacing: 0) {
                Text(target.host + ":" + String(target.port))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Text(state.error == nil ? "已连接" : "连接失败")
                    .font(.system(size: 10))
                    .foregroundColor(state.error == nil
                                     ? Color(red: 0.25, green: 0.82, blue: 0.48)
                                     : Color(red: 1, green: 0.42, blue: 0.42))
            }

            Spacer()

            Button {
                state.error = nil
                state.reload?()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color(white: 0.8))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(red: 0.06, green: 0.07, blue: 0.09))
    }

    private func errorOverlay(_ err: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 34))
                .foregroundColor(Color(red: 1, green: 0.42, blue: 0.42))
            Text("连不上后端")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Text(err)
                .font(.system(size: 12))
                .foregroundColor(Color(white: 0.6))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("确认后端在跑、地址端口对、用的是 --host 0.0.0.0")
                .font(.system(size: 11))
                .foregroundColor(Color(white: 0.45))
                .multilineTextAlignment(.center)

            HStack(spacing: 10) {
                Button("重试") {
                    state.error = nil
                    state.reload?()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .background(Color(red: 0.21, green: 0.82, blue: 0.88))
                .foregroundColor(Color(red: 0.03, green: 0.07, blue: 0.09))
                .cornerRadius(10)

                Button("换地址") { onClose() }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(Color(white: 0.16))
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .font(.system(size: 14, weight: .medium))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.92))
    }
}

struct ConsoleWebView: UIViewRepresentable {
    let target: Target
    @ObservedObject var state: WebState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true

        let web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = false
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.bounces = false

        state.reload = { [weak web] in
            guard let web = web else { return }
            state.loading = true
            if let url = target.consoleURL {
                web.load(URLRequest(url: url,
                                    cachePolicy: .reloadIgnoringLocalCacheData,
                                    timeoutInterval: 20))
            }
        }

        if let url = target.consoleURL {
            DispatchQueue.main.async {
                state.loading = true
                web.load(URLRequest(url: url,
                                    cachePolicy: .reloadIgnoringLocalCacheData,
                                    timeoutInterval: 20))
            }
        } else {
            DispatchQueue.main.async { state.error = "地址不合法" }
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let state: WebState
        init(state: WebState) { self.state = state }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async { self.state.loading = true }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.state.loading = false
                self.state.error = nil
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            showFail(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            showFail(error)
        }

        private func showFail(_ error: Error) {
            let ns = error as NSError
            if ns.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.state.loading = false
                self.state.error = "\(ns.localizedDescription)（\(ns.code)）"
            }
        }
    }
}
