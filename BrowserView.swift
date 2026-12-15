import SwiftUI
import WebKit
import Observation

@Observable
final class BrowserModel {
    let webView: WKWebView
    var urlText = ""
    var canGoBack = false
    var canGoForward = false
    var isLoading = false
    var desktopMode = false
    var isHome = true
    @ObservationIgnored private var observers: [NSKeyValueObservation] = []

    init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true

        observers = [
            webView.observe(\.canGoBack) { [weak self] web, _ in
                DispatchQueue.main.async { self?.canGoBack = web.canGoBack }
            },
            webView.observe(\.canGoForward) { [weak self] web, _ in
                DispatchQueue.main.async { self?.canGoForward = web.canGoForward }
            },
            webView.observe(\.isLoading) { [weak self] web, _ in
                DispatchQueue.main.async { self?.isLoading = web.isLoading }
            },
            webView.observe(\.url) { [weak self] web, _ in
                DispatchQueue.main.async {
                    if let url = web.url { self?.urlText = url.absoluteString }
                }
            }
        ]
    }

    func load(_ text: String) {
        let input = text.trimmingCharacters(in: .whitespaces)
        guard !input.isEmpty else { return }

        var url: URL?
        if input.hasPrefix("http://") || input.hasPrefix("https://") {
            url = URL(string: input)
        } else if input.contains(".") && !input.contains(" ") {
            url = URL(string: "https://" + input)
        } else {
            let query = input.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? input
            url = URL(string: "https://www.google.com/search?q=\(query)")
        }
        if let url {
            isHome = false
            webView.load(URLRequest(url: url))
        }
    }

    func goHome() {
        isHome = true
        urlText = ""
    }

    func toggleDesktopMode() {
        desktopMode.toggle()
        webView.configuration.defaultWebpagePreferences.preferredContentMode =
            desktopMode ? .desktop : .mobile
        webView.reload()
    }
}

struct WebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct BrowserView: View {
    @State private var model = BrowserModel()
    @State private var sites = SiteStore()
    @FocusState private var focused: Bool
    @Environment(\.openURL) private var openURL

    private var addressIcon: String {
        if model.isHome { return "magnifyingglass" }
        return model.urlText.hasPrefix("https") ? "lock.fill" : "globe"
    }

    var body: some View {
        VStack(spacing: 0) {
            addressBar

            ZStack(alignment: .top) {
                WebViewRepresentable(webView: model.webView)

                if model.isHome {
                    BrowserHomeView(sites: sites) { url in
                        model.load(url)
                    }
                    .background(Color(.systemBackground))
                }

                if model.isLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(Color.accentColor)
                }
            }

            toolbar
        }
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Image(systemName: addressIcon)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField("Pesquise ou digite o endereço", text: $model.urlText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .focused($focused)
                .onSubmit {
                    model.load(model.urlText)
                    focused = false
                }

            if focused && !model.urlText.isEmpty {
                Button { model.urlText = "" } label: {
                    Label("Limpar endereço", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: Capsule())
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var toolbar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                Button { model.webView.goBack() } label: {
                    Label("Voltar", systemImage: "chevron.left")
                }
                .disabled(!model.canGoBack || model.isHome)

                Spacer()

                Button { model.webView.goForward() } label: {
                    Label("Avançar", systemImage: "chevron.right")
                }
                .disabled(!model.canGoForward || model.isHome)

                Spacer()

                Button { model.webView.reload() } label: {
                    Label("Recarregar", systemImage: "arrow.clockwise")
                }
                .disabled(model.isHome)

                Spacer()

                Button { model.goHome() } label: {
                    Label("Atalhos", systemImage: "house")
                }

                Spacer()

                Button { model.toggleDesktopMode() } label: {
                    Label(model.desktopMode ? "Usar versão para celular" : "Usar versão para computador",
                          systemImage: model.desktopMode ? "desktopcomputer" : "iphone")
                }

                Spacer()

                Button {
                    if let url = model.webView.url { openURL(url) }
                } label: {
                    Label("Abrir no Safari", systemImage: "arrow.up.forward.app")
                }
                .disabled(model.isHome)
            }
            .font(.title3)
            .labelStyle(.iconOnly)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .background(.bar)
    }
}
