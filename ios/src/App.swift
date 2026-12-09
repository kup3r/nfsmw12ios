import SwiftUI
import UniformTypeIdentifiers

@main
struct NFSApp: App {
    var body: some Scene { WindowGroup { GameScreen().preferredColorScheme(.dark) } }
}

struct GameScreen: View {
    @Environment(\.scenePhase) private var phase
    @State private var source: URL?
    @State private var choose = false
    @State private var importingFolder = false
    @State private var bootRequested = false
    @State private var errorText: String?
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if bootRequested, let source {
                GameSurface(source: source) { errorText = $0 }
                    .ignoresSafeArea()
            } else {
                VStack(spacing: 16) {
                    Text("MOST WANTED U").font(.system(size: 28, weight: .black, design: .rounded))
                    Text("Experimental iOS runtime").foregroundStyle(.secondary)
                    Text("Select the same game edition used to build this app. Startup logs are saved in Documents/Logs/boot.log.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    HStack {
                        Button("Select .wua") { importingFolder = false; choose = true }
                        Button("Select game folder") { importingFolder = true; choose = true }
                    }.buttonStyle(.bordered)
                    if let source {
                        Text(source.lastPathComponent).font(.caption)
                        Button("START GAME") { bootRequested = true }.buttonStyle(.borderedProminent).tint(.red)
                    }
                    Text("FPS · Frame time · Memory · Thermal: unavailable").font(.caption2).foregroundStyle(.secondary)
                }.padding(24).frame(maxWidth: 620)
            }
        }
        .fileImporter(isPresented: $choose, allowedContentTypes: importingFolder ? [.folder] : [UTType(filenameExtension: "wua") ?? .data]) { result in
            switch result {
            case .success(let url): source = url
            case .failure(let error): errorText = error.localizedDescription
            }
        }
        .onChange(of: phase) { state in NFSGameBridge.setActive(state == .active) }
        .alert("Startup issue", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK") { bootRequested = false; errorText = nil }
        } message: { Text(errorText ?? "") }
        .statusBarHidden()
    }
}
