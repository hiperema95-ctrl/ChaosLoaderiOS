import SwiftUI
import UniformTypeIdentifiers

struct SA1RootContainerView: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ZStack {
            Sonic06ChevronBackground()

            if store.inWorkspace {
                SA1MainWorkspaceView()
            } else {
                SA1GameSelectScreen()
            }
        }
        .alert("Modifiche salvate su EdgyiOS", isPresented: $store.showSaveConfirmation) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Backup pre-salvataggio creato (\(store.lastSavedBackupId ?? "OK")). Apri LiveContainer e avvia EdgyiOS manualmente per giocare con le mod attive.")
        }
    }
}

private struct Sonic06MenuChoice: Identifiable {
    let id: Int
    let title: String
    let description: String
    let tab: Int
}

struct SA1GameSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var selectedIndex: Int = 0

    private let menuChoices: [Sonic06MenuChoice] = [
        Sonic06MenuChoice(id: 0, title: "EDGYIOS — MOD MANAGER", description: "Collega la cartella ShadowRecomp in LiveContainer e gestisci le mod installate.", tab: 0),
        Sonic06MenuChoice(id: 1, title: "CATALOGO GAMEBANANA", description: "Sfoglia tutte le mod ShadowRecomp (inclusa Reloaded 741459) e scaricale.", tab: 1),
        Sonic06MenuChoice(id: 2, title: "CODICI SHADOWRECOMP", description: "Attiva le patch native compatibili con iOS arm64 Zero-JIT.", tab: 2),
        Sonic06MenuChoice(id: 3, title: "BACKUP & RIPRISTINO", description: "Ripristina rapidamente la configurazione originale salvata automaticamente.", tab: 3)
    ]

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: "MAIN MENU")

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Official EdgyiOS GitHub Logo + Title (ONLY EdgyiOS)
                    HStack(spacing: 14) {
                        AsyncImage(url: ModManagerStore.edgyLogoURL) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                            default:
                                ZStack {
                                    SA1Palette.panelTop
                                    Image(systemName: "bolt.shield.fill")
                                        .font(.title)
                                        .foregroundColor(SA1Palette.crimsonLight)
                                }
                            }
                        }
                        .frame(width: 68, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(SA1Palette.chromeLight.opacity(0.7), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.55), radius: 8, y: 4)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("EDGYIOS")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .tracking(2)
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.7), radius: 3, y: 1)
                            Text("Shadow The Hedgehog Recompiled · iOS")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(SA1Palette.mutedSky)
                            Text("hiperema95-ctrl/edgyios · GameBanana 26416")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                    }
                    .padding(.top, 6)

                    // Sonic '06 Stepped Selection Menu
                    VStack(spacing: 8) {
                        ForEach(menuChoices) { choice in
                            let isSelected = choice.id == selectedIndex
                            Button {
                                selectedIndex = choice.id
                                SA1Feedback.confirm()
                                store.activeTab = choice.tab
                                store.inWorkspace = true
                            } label: {
                                HStack(spacing: 10) {
                                    if isSelected {
                                        Text(">>>")
                                            .font(.system(.callout, design: .monospaced).weight(.black))
                                            .foregroundColor(SA1Palette.cyanGlow)
                                    } else {
                                        Color.clear.frame(width: 30, height: 1)
                                    }

                                    Text(choice.title)
                                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                                        .tracking(1.1)
                                        .foregroundColor(.white)
                                        .shadow(color: .black.opacity(0.75), radius: 2, y: 1)

                                    Spacer()
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .background(
                                    Group {
                                        if isSelected {
                                            LinearGradient(
                                                colors: [Color.black.opacity(0.92), SA1Palette.abyss.opacity(0.85), Color.clear],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        } else {
                                            Color.clear
                                        }
                                    }
                                )
                                .clipShape(SA1BevelShape(slant: 10))
                                .overlay(
                                    SA1BevelShape(slant: 10)
                                        .stroke(isSelected ? SA1Palette.cyanGlow.opacity(0.45) : Color.clear, lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button("APRI EDGYIOS") {
                        SA1Feedback.confirm()
                        store.activeTab = 0
                        store.inWorkspace = true
                    }
                    .buttonStyle(SA1GoldButtonStyle())
                    .padding(.top, 6)
                }
                .padding(20)
            }

            // Sonic '06 Bottom Royal-Blue Glass Description Bar + Chrome Trim
            VStack(spacing: 0) {
                Text(menuChoices[selectedIndex].description)
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        LinearGradient(
                            colors: [SA1Palette.deepCobalt, SA1Palette.royalBlue.opacity(0.85), SA1Palette.deepCobalt],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(SA1Palette.cyanGlow.opacity(0.45), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.88))

                LinearGradient(
                    colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 10)
            }
        }
    }
}

struct SA1MainWorkspaceView: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        VStack(spacing: 0) {
            // Sonic '06 Brushed Chrome + Crimson Top Bar
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 8)

            HStack(spacing: 12) {
                Button {
                    SA1Feedback.move()
                    store.inWorkspace = false
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                        Text("EDGYIOS")
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .tracking(1.4)
                    }
                    .foregroundColor(.white)
                }

                Spacer()

                Button(store.hasUnsavedChanges ? "SALVA*" : "SALVA") {
                    store.saveChanges()
                }
                .buttonStyle(SA1CobaltButtonStyle())
                .disabled(!store.isConnected)
                .opacity(store.isConnected ? 1.0 : 0.45)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimson, SA1Palette.crimsonLight, SA1Palette.crimsonDark],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )

            TabView(selection: $store.activeTab) {
                InstalledModsScreen()
                    .tabItem { Label("Mod", systemImage: "square.stack.3d.up.fill") }
                    .tag(0)

                GameBananaScreen()
                    .tabItem { Label("Catalogo", systemImage: "globe") }
                    .tag(1)

                CodesScreen()
                    .tabItem { Label("Codici", systemImage: "slider.horizontal.3") }
                    .tag(2)

                BackupScreen()
                    .tabItem { Label("Backup", systemImage: "arrow.counterclockwise.circle.fill") }
                    .tag(3)
            }
            .tint(SA1Palette.cyanGlow)
        }
    }
}

struct InstalledModsScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var showFolderPicker = false
    @State private var showSentinelPicker = false
    @State private var showModImporter = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(store.isConnected ? "Cartella EdgyiOS collegata" : "Collega EdgyiOS (LiveContainer)")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundColor(.white)

                    Text(store.statusBanner)
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)

                    if let url = store.gameFolderURL {
                        Text(url.lastPathComponent)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(SA1Palette.cyanGlow)
                        if !store.detectedSentinels.isEmpty {
                            Text("Marcatori: \(store.detectedSentinels.joined(separator: " · "))")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.emerald)
                        }
                    }

                    HStack(spacing: 10) {
                        Button("Seleziona Cartella") {
                            showFolderPicker = true
                        }
                        .buttonStyle(SA1GoldButtonStyle())

                        Button("File Marcatore") {
                            showSentinelPicker = true
                        }
                        .buttonStyle(SA1CobaltButtonStyle())
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                if store.isConnected {
                    HStack {
                        Text("Mod Installate (\(store.mods.filter(\.enabled).count)/\(store.mods.count))")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundColor(.white)
                        Spacer()
                        Button("Importa ZIP") {
                            showModImporter = true
                        }
                        .buttonStyle(SA1CobaltButtonStyle())
                    }

                    if store.mods.isEmpty {
                        Text("Nessuna mod trovata in mods/. Scaricale dalla scheda Catalogo oppure importa un archivio .zip.")
                            .font(.subheadline)
                            .foregroundColor(SA1Palette.mutedSky)
                            .padding(20)
                            .frame(maxWidth: .infinity)
                            .sa1Panel()
                    } else {
                        VStack(spacing: 10) {
                            ForEach(Array(store.mods.enumerated()), id: \.element.id) { idx, mod in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(alignment: .top, spacing: 12) {
                                        Button {
                                            store.toggleMod(mod.folderName)
                                        } label: {
                                            Image(systemName: mod.enabled ? "checkmark.square.fill" : "square")
                                                .font(.title2)
                                                .foregroundColor(mod.enabled ? SA1Palette.cyanGlow : SA1Palette.mutedSky)
                                        }

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(mod.name)
                                                .font(.headline)
                                                .foregroundColor(.white)
                                            Text("v\(mod.version) · \(mod.author) · \(mod.category)")
                                                .font(.caption)
                                                .foregroundColor(SA1Palette.mutedSky)
                                            Text("mods/\(mod.folderName)")
                                                .font(.system(.caption2, design: .monospaced))
                                                .foregroundColor(SA1Palette.mutedSky)
                                        }
                                        Spacer()
                                    }

                                    if mod.hasDllWarning {
                                        Text("Attenzione: contiene .dll Windows (su iOS arm64 vengono caricati solo gli asset).")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundColor(.yellow)
                                    }

                                    HStack(spacing: 10) {
                                        Button {
                                            store.moveMod(mod.folderName, up: true)
                                        } label: {
                                            Label("Su", systemImage: "arrow.up")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .disabled(idx == 0)

                                        Button {
                                            store.moveMod(mod.folderName, up: false)
                                        } label: {
                                            Label("Giù", systemImage: "arrow.down")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .disabled(idx == store.mods.count - 1)

                                        Spacer()

                                        Button(role: .destructive) {
                                            store.removeMod(mod.folderName)
                                        } label: {
                                            Label("Rimuovi", systemImage: "trash")
                                                .font(.caption.weight(.semibold))
                                        }
                                    }
                                    .foregroundColor(.white.opacity(0.88))
                                }
                                .padding(14)
                                .sa1Panel()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Sonic06ChevronBackground())
        .sheet(isPresented: $showFolderPicker) {
            DocumentPickerView(contentTypes: [.folder]) { urls in
                if let first = urls.first { store.attachPickedURL(first) }
            }
        }
        .sheet(isPresented: $showSentinelPicker) {
            DocumentPickerView(contentTypes: [.item]) { urls in
                if let first = urls.first { store.attachPickedURL(first) }
            }
        }
        .sheet(isPresented: $showModImporter) {
            DocumentPickerView(contentTypes: [.zip, .folder], allowsMultipleSelection: true) { urls in
                store.importLocalModURLs(urls)
            }
        }
    }
}

struct GameBananaScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var searchText = ""
    @State private var selectedDetail: GBModDetail?
    @State private var loadingDetail = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Catalogo Completo GameBanana")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundColor(.white)

                    Picker("Hub GameBanana", selection: $store.catalogGameId) {
                        Text("ShadowRecomp PC (26416)").tag(26416)
                        Text("Hub Classico (6218)").tag(6218)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.catalogGameId) { _, _ in
                        Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                    }

                    Picker("Ordina per", selection: $store.catalogSort) {
                        Text("Più scaricate").tag("Generic_MostDownloaded")
                        Text("Più apprezzate").tag("Generic_MostLiked")
                        Text("Più recenti").tag("Generic_Newest")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.catalogSort) { _, _ in
                        Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                    }

                    HStack(spacing: 8) {
                        TextField("Cerca nome, ID (741459) o URL...", text: $searchText)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.search)
                            .onSubmit {
                                Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                            }
                        Button("Cerca") {
                            Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                        }
                        .buttonStyle(SA1GoldButtonStyle())
                    }

                    Text("Mostrate \(store.catalogMods.count) di \(max(store.catalogTotalCount, store.catalogMods.count)) mod")
                        .font(.caption2)
                        .foregroundColor(SA1Palette.mutedSky)
                }
                .padding(16)
                .sa1Panel()

                if store.isLoadingCatalog && store.catalogMods.isEmpty {
                    ProgressView("Caricamento catalogo GameBanana...")
                        .tint(SA1Palette.cyanGlow)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(30)
                } else {
                    ForEach(store.catalogMods) { mod in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(mod.name)
                                .font(.headline)
                                .foregroundColor(.white)
                            Text("\(mod.author) · \(mod.category) · ID \(mod.id) · \(mod.likes) like")
                                .font(.caption)
                                .foregroundColor(SA1Palette.mutedSky)

                            Button {
                                loadingDetail = true
                                Task {
                                    let detail = await store.fetchGameBananaDetail(for: mod)
                                    loadingDetail = false
                                    selectedDetail = detail
                                }
                            } label: {
                                Text(store.isInstallingModId == mod.id ? "Installo..." : "Scegli File e Installa")
                            }
                            .buttonStyle(SA1CobaltButtonStyle())
                            .disabled(store.isInstallingModId != nil)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sa1Panel()
                    }

                    if !store.catalogIsComplete {
                        Button("Carica Altre Mod") {
                            Task {
                                await store.fetchGameBananaCatalog(search: searchText, page: store.catalogPage + 1, append: true)
                            }
                        }
                        .buttonStyle(SA1GoldButtonStyle())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                }
            }
            .padding(16)
        }
        .background(Sonic06ChevronBackground())
        .task {
            if store.catalogMods.isEmpty {
                await store.fetchGameBananaCatalog(page: 1, append: false)
            }
        }
        .sheet(item: Binding(
            get: { selectedDetail.map { DetailWrapper(detail: $0) } },
            set: { if $0 == nil { selectedDetail = nil } }
        )) { wrapper in
            ModDetailSheet(detail: wrapper.detail) { file in
                selectedDetail = nil
                Task {
                    await store.downloadAndInstallGameBananaMod(summary: wrapper.detail.summary, file: file)
                }
            }
        }
    }
}

private struct DetailWrapper: Identifiable {
    let id = UUID()
    let detail: GBModDetail
}

private struct ModDetailSheet: View {
    let detail: GBModDetail
    let onInstallFile: (GBModFile) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(detail.summary.name)
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                    Text("\(detail.summary.author) · \(detail.summary.category) · ID \(detail.summary.id)")
                        .font(.caption)
                        .foregroundColor(SA1Palette.cyanGlow)
                    Text(detail.descriptionText.prefix(500))
                        .font(.subheadline)
                        .foregroundColor(SA1Palette.mutedSky)

                    Text("File scaricabili")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.top, 6)

                    ForEach(detail.files) { file in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(file.filename)
                                .font(.system(.caption, design: .monospaced).weight(.semibold))
                                .foregroundColor(.white)
                            if file.mayContainDll {
                                Text("Attenzione: possibile DLL Windows (su iOS verranno caricati solo gli asset).")
                                    .font(.caption2)
                                    .foregroundColor(.yellow)
                            }
                            Button("Scarica e Installa") {
                                onInstallFile(file)
                            }
                            .buttonStyle(SA1GoldButtonStyle())
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sa1Panel()
                    }
                }
                .padding(18)
            }
            .background(SA1Palette.abyss.ignoresSafeArea())
            .navigationTitle("Dettagli Mod")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct CodesScreen: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Codici Integrati ShadowRecomp")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundColor(.white)
                    Text("Patch native compatibili con iOS arm64 Zero-JIT salvate in Default.json → EnabledCodes.")
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                ForEach(store.codes) { code in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(code.name)
                                .font(.headline)
                                .foregroundColor(.white)
                            Text(code.descriptionText)
                                .font(.caption)
                                .foregroundColor(SA1Palette.mutedSky)
                            Text("\(code.category) · \(code.id)")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { code.enabled },
                            set: { _ in store.toggleCode(code.id) }
                        ))
                        .labelsHidden()
                        .tint(SA1Palette.cyanGlow)
                        .disabled(!store.isConnected)
                    }
                    .padding(14)
                    .sa1Panel()
                }
            }
            .padding(16)
        }
        .background(Sonic06ChevronBackground())
    }
}

struct BackupScreen: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Backup Automatici & Ripristino")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundColor(.white)
                    Text("Prima di ogni salvataggio viene creata una copia sicura in mods/.modloader/backups/.")
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)
                    Button("Crea Backup Ora") {
                        store.createManualBackup()
                    }
                    .buttonStyle(SA1GoldButtonStyle())
                    .disabled(!store.isConnected)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                ForEach(store.backups) { snap in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(snap.label)
                                .font(.headline)
                                .foregroundColor(.white)
                            Spacer()
                            if snap.isOriginal {
                                Text("Originale")
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(SA1Palette.cyanGlow)
                            }
                        }
                        Text("\(snap.enabledMods.count) mod attive · \(snap.enabledCodes.count) codici · \(snap.id)")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(SA1Palette.mutedSky)
                        Button("Ripristina Backup") {
                            store.restoreBackup(snap)
                        }
                        .buttonStyle(SA1CobaltButtonStyle())
                        .disabled(!store.isConnected)
                        .padding(.top, 4)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sa1Panel()
                }
            }
            .padding(16)
        }
        .background(Sonic06ChevronBackground())
    }
}
