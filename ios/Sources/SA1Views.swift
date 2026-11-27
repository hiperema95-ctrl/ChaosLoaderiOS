import SwiftUI
import UniformTypeIdentifiers

struct SA1RootContainerView: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [SA1Palette.abyss, SA1Palette.deepCobalt, SA1Palette.abyss],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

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

struct SA1GameSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var selectedIndex: Int = 0

    private var focused: GamePortInfo {
        ModManagerStore.supportedGames[selectedIndex]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Selezione Titolo · LiveContainer")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(SA1Palette.gold)
                    Text("Sonic iOS Mod Manager")
                        .font(.system(size: 36, weight: .black, design: .rounded).italic())
                        .foregroundColor(.white)
                    Text("Mod manager stile Sonic Adventure 1 per EdgyiOS e i futuri porting Sonic su iOS.")
                        .font(.subheadline)
                        .foregroundColor(SA1Palette.mutedSky)
                }

                VStack(spacing: 12) {
                    ForEach(Array(ModManagerStore.supportedGames.enumerated()), id: \.element.id) { idx, game in
                        let isSelected = idx == selectedIndex
                        Button {
                            selectedIndex = idx
                            SA1Feedback.move()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(game.title)
                                            .font(.system(.title3, design: .rounded).weight(.heavy).italic())
                                            .foregroundColor(.white)
                                        Text(game.isActive ? "Attivo" : "Prossimamente")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundColor(game.isActive ? SA1Palette.gold : SA1Palette.mutedSky)
                                    }
                                    Text(game.subtitle)
                                        .font(.caption)
                                        .foregroundColor(SA1Palette.mutedSky)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .foregroundColor(isSelected ? SA1Palette.gold : SA1Palette.mutedSky)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: isSelected
                                        ? [SA1Palette.crimson.opacity(0.92), SA1Palette.deepCobalt]
                                        : [SA1Palette.panelTop.opacity(0.9), SA1Palette.panelBottom],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(SA1BevelShape(slant: 12))
                            .overlay(
                                SA1BevelShape(slant: 12)
                                    .stroke(isSelected ? SA1Palette.gold : SA1Palette.borderSky, lineWidth: isSelected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text(focused.title)
                        .font(.system(.title2, design: .rounded).weight(.black).italic())
                        .foregroundColor(.white)
                    Text(focused.engine)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(SA1Palette.gold)
                    Text(focused.liveContainerPathHint)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(SA1Palette.mutedSky)

                    if focused.isActive {
                        Button("Gestisci EdgyiOS") {
                            SA1Feedback.confirm()
                            store.inWorkspace = true
                        }
                        .buttonStyle(SA1GoldButtonStyle())
                        .padding(.top, 4)
                    } else {
                        Text("Questo porting sarà abilitato nei prossimi aggiornamenti.")
                            .font(.caption)
                            .foregroundColor(SA1Palette.mutedSky)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()
            }
            .padding(20)
        }
    }
}

struct SA1MainWorkspaceView: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var activeTab = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    SA1Feedback.move()
                    store.inWorkspace = false
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("EdgyiOS")
                            .font(.system(.headline, design: .rounded).weight(.black).italic())
                    }
                    .foregroundColor(.white)
                }

                Spacer()

                Button(store.hasUnsavedChanges ? "Salva*" : "Salva") {
                    store.saveChanges()
                }
                .buttonStyle(SA1GoldButtonStyle())
                .disabled(!store.isConnected)
                .opacity(store.isConnected ? 1.0 : 0.45)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(SA1Palette.abyss.opacity(0.95))

            TabView(selection: $activeTab) {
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
            .tint(SA1Palette.gold)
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
                // Directory Connector Card
                VStack(alignment: .leading, spacing: 10) {
                    Text(store.isConnected ? "Cartella EdgyiOS collegata" : "Collega EdgyiOS (LiveContainer)")
                        .font(.system(.title3, design: .rounded).weight(.heavy).italic())
                        .foregroundColor(.white)

                    Text(store.statusBanner)
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)

                    if let url = store.gameFolderURL {
                        Text(url.lastPathComponent)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(SA1Palette.gold)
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
                            .font(.system(.headline, design: .rounded).weight(.bold).italic())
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
                                                .foregroundColor(mod.enabled ? SA1Palette.gold : SA1Palette.mutedSky)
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
                                            .foregroundColor(SA1Palette.gold)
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
        .background(SA1Palette.abyss.ignoresSafeArea())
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
                    Text("Catalogo GameBanana")
                        .font(.system(.title3, design: .rounded).weight(.heavy).italic())
                        .foregroundColor(.white)

                    Picker("Hub GameBanana", selection: $store.catalogGameId) {
                        Text("ShadowRecomp PC (26416)").tag(26416)
                        Text("Hub Classico (6218)").tag(6218)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.catalogGameId) { _, _ in
                        Task { await store.fetchGameBananaCatalog(search: searchText) }
                    }

                    HStack(spacing: 8) {
                        TextField("Cerca mod su GameBanana...", text: $searchText)
                            .textFieldStyle(.roundedBorder)
                            .submitLabel(.search)
                            .onSubmit {
                                Task { await store.fetchGameBananaCatalog(search: searchText) }
                            }
                        Button("Cerca") {
                            Task { await store.fetchGameBananaCatalog(search: searchText) }
                        }
                        .buttonStyle(SA1GoldButtonStyle())
                    }
                }
                .padding(16)
                .sa1Panel()

                if store.isLoadingCatalog {
                    ProgressView("Caricamento da GameBanana...")
                        .tint(SA1Palette.gold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(30)
                } else {
                    ForEach(store.catalogMods) { mod in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(mod.name)
                                .font(.headline)
                                .foregroundColor(.white)
                            Text("\(mod.author) · \(mod.category) · \(mod.likes) like")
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
                }
            }
            .padding(16)
        }
        .background(SA1Palette.abyss.ignoresSafeArea())
        .task {
            if store.catalogMods.isEmpty {
                await store.fetchGameBananaCatalog()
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
                        .font(.system(.title2, design: .rounded).weight(.black).italic())
                        .foregroundColor(.white)
                    Text("\(detail.summary.author) · \(detail.summary.category)")
                        .font(.caption)
                        .foregroundColor(SA1Palette.gold)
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
                                    .foregroundColor(SA1Palette.gold)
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
                        .font(.system(.title3, design: .rounded).weight(.heavy).italic())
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
                                .foregroundColor(SA1Palette.gold)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { code.enabled },
                            set: { _ in store.toggleCode(code.id) }
                        ))
                        .labelsHidden()
                        .tint(SA1Palette.gold)
                        .disabled(!store.isConnected)
                    }
                    .padding(14)
                    .sa1Panel()
                }
            }
            .padding(16)
        }
        .background(SA1Palette.abyss.ignoresSafeArea())
    }
}

struct BackupScreen: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Backup Automatici & Ripristino")
                        .font(.system(.title3, design: .rounded).weight(.heavy).italic())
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
                                    .foregroundColor(SA1Palette.gold)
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
        .background(SA1Palette.abyss.ignoresSafeArea())
    }
}
