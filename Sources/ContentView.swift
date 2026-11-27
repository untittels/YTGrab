import SwiftUI

struct ContentView: View {
    @StateObject private var dl = Downloader()
    @State private var urlText = ""
    @State private var quality: Downloader.Quality = .best
    @State private var shareItem: URL?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextField("Paste a YouTube URL", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { start() }

                Picker("Quality", selection: $quality) {
                    ForEach(Downloader.Quality.allCases) { q in Text(q.rawValue).tag(q) }
                }
                .pickerStyle(.segmented)

                Button(action: start) {
                    Label("Download", systemImage: "arrow.down.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlText.isEmpty || isWorking)

                statusView
                Spacer()
            }
            .padding()
            .navigationTitle("YTGrab")
            .sheet(item: $shareItem) { url in ShareSheet(items: [url]) }
        }
    }

    private var isWorking: Bool {
        switch dl.phase {
        case .fetching, .downloading, .muxing: return true
        default: return false
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch dl.phase {
        case .idle:
            EmptyView()
        case .fetching:
            ProgressView("Finding streams…")
        case .downloading(let label, let p):
            VStack {
                ProgressView(value: p) { Text(label) }
                Text("\(Int(p * 100))%").font(.caption).monospacedDigit()
            }
        case .muxing:
            ProgressView("Merging video + audio…")
        case .done(let url):
            VStack(spacing: 12) {
                Label("Saved to Files", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Button("Share / Save Elsewhere") { shareItem = url }
                    .buttonStyle(.bordered)
            }
        case .failed(let msg):
            Label(msg, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .font(.callout)
        }
    }

    private func start() {
        Task { await dl.grab(from: urlText, quality: quality) }
    }
}

// URL conforms to Identifiable so it can drive .sheet(item:)
extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
