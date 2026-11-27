import SwiftUI
import UniformTypeIdentifiers

struct SA1RootContainerView: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        ZStack {
            Sonic06ChevronBackground()

            switch store.flowStep {
            case .gameSelect:
                Sonic06GameSelectScreen()
            case .folderSelect:
                Sonic06FolderSelectScreen()
            case .hub:
                Sonic06HubScreen()
            case .installedMods:
                InstalledModsScreen()
            case .catalog:
                GameBananaScreen()
            }
        }
        .alert("Modifiche salvate e verificate", isPresented: $store.showSaveConfirmation) {
            if store.isLocalExportMode {
                Button("Esporta in EdgyiOS") {
                    store.exportModsFolderNow()
                }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.lastSaveSummary.isEmpty
                 ? "Profilo salvato in \(store.resolvedModsPathDisplay). Apri EdgyiOS manualmente per giocare."
                 : store.lastSaveSummary)
        }
        .alert("Versione Base Ripristinata", isPresented: $store.showRestoreConfirmationAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("EdgyiOS è stato riportato allo stato originale pulito (senza mod né cheat attivi). Potrai riscaricarli in qualsiasi momento.")
        }
        .alert("Errore Scrittura / Permessi iOS", isPresented: Binding(
            get: { store.lastErrorAlert != nil },
            set: { if !$0 { store.lastErrorAlert = nil } }
        )) {
            if store.offerLocalExportOnError {
                Button("Usa Area Persistente + Esporta") {
                    store.lastErrorAlert = nil
                    store.connectLocalExportWorkspace()
                }
            } else if !store.mods.isEmpty {
                Button("Esporta cartella mods/") {
                    store.lastErrorAlert = nil
                    store.exportModsFolderNow()
                }
            }
            Button("OK", role: .cancel) {
                store.lastErrorAlert = nil
            }
        } message: {
            Text(store.lastErrorAlert ?? "")
        }
    }
}

// MARK: - Reusable Sonic '06 Bottom Description & Chrome Bar

private struct Sonic06BottomDescriptionBar: View {
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            Text(text)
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

private struct Sonic06MenuRowButton: View {
    let title: String
    let isHighlighted: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isHighlighted {
                    Text(">>>")
                        .font(.system(.callout, design: .monospaced).weight(.black))
                        .foregroundColor(SA1Palette.cyanGlow)
                } else {
                    Color.clear.frame(width: 30, height: 1)
                }

                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.heavy))
                    .tracking(1.1)
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.75), radius: 2, y: 1)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .background(
                Group {
                    if isHighlighted {
                        LinearGradient(
                            colors: [Color.black.opacity(0.92), SA1Palette.abyss.opacity(0.85), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    } else {
                        Color.black.opacity(0.32)
                    }
                }
            )
            .clipShape(SA1BevelShape(slant: 10))
            .overlay(
                SA1BevelShape(slant: 10)
                    .stroke(isHighlighted ? SA1Palette.cyanGlow.opacity(0.55) : Color.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct EdgyLogoHeaderCard: View {
    let subtitle: String

    var body: some View {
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
                Text(subtitle)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(SA1Palette.mutedSky)
                    .lineLimit(2)
            }
        }
    }
}

// MARK: - STEP 1: GAME SELECT (ONLY EdgyiOS)

struct Sonic06GameSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: "GAME SELECT · 1/3")

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    EdgyLogoHeaderCard(subtitle: "Shadow The Hedgehog Recompiled · iOS")
                        .padding(.top, 8)

                    Text("SCEGLI GIOCO")
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .tracking(1.6)
                        .foregroundColor(.white)

                    Sonic06MenuRowButton(title: "EDGYIOS", isHighlighted: true) {
                        SA1Feedback.confirm()
                        store.flowStep = .folderSelect
                    }

                    Button("SELEZIONA EDGYIOS") {
                        SA1Feedback.confirm()
                        store.flowStep = .folderSelect
                    }
                    .buttonStyle(SA1GoldButtonStyle())
                    .padding(.top, 4)
                }
                .padding(20)
            }

            Sonic06BottomDescriptionBar(
                text: "EdgyiOS: Seleziona il gioco per collegare la cartella su Feather, LiveContainer o App File."
            )
        }
    }
}

// MARK: - STEP 2: UNIVERSAL FOLDER SELECT (Feather / LiveContainer / App File)

struct Sonic06FolderSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var showFolderPicker = false

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: "SELECT FOLDER · 2/3")

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button {
                        SA1Feedback.move()
                        store.flowStep = .gameSelect
                    } label: {
                        Label("Indietro", systemImage: "chevron.left")
                            .font(.caption.weight(.bold))
                            .foregroundColor(SA1Palette.cyanGlow)
                    }

                    EdgyLogoHeaderCard(subtitle: "Compatibile con Feather e LiveContainer")

                    Text(store.statusBanner)
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sa1Panel()

                    VStack(spacing: 10) {
                        if store.detectedLiveContainerURL != nil {
                            Sonic06MenuRowButton(title: "EDGYIOS RILEVATO IN LIVECONTAINER", isHighlighted: true) {
                                store.connectDetectedLiveContainer()
                            }
                        }

                        if store.isConnected && store.isWriteVerified {
                            Sonic06MenuRowButton(title: "CONTINUA (\(store.connectedFolderDisplayName))", isHighlighted: store.detectedLiveContainerURL == nil) {
                                SA1Feedback.confirm()
                                store.scanGameFolder()
                                store.flowStep = .hub
                            }
                        }

                        Sonic06MenuRowButton(
                            title: "SELEZIONA CARTELLA EDGYIOS (FEATHER)",
                            isHighlighted: store.detectedLiveContainerURL == nil && !(store.isConnected && store.isWriteVerified)
                        ) {
                            SA1Feedback.confirm()
                            showFolderPicker = true
                        }

                        Sonic06MenuRowButton(
                            title: "AREA PERSISTENTE + ESPORTA IN EDGYIOS",
                            isHighlighted: false
                        ) {
                            store.connectLocalExportWorkspace()
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Come collegare EdgyiOS su Feather e LiveContainer")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                        Text("• Feather: tocca \"SELEZIONA CARTELLA EDGYIOS\", entra dentro \"Su iPhone → EdgyiOS\" (o \"ShadowRecomp\") e tocca \"Apri\" in alto a destra (i file dentro sono grigi perché stai selezionando la cartella).\n• LiveContainer: se EdgyiOS è in LiveContainer viene rilevato automaticamente qui sopra; se invece EdgyiOS è su Feather e SonicModiOS è in LiveContainer, usa \"AREA PERSISTENTE + ESPORTA IN EDGYIOS\" per scaricare/estrarre le mod e salvarle in 1 tap dentro EdgyiOS → ShadowRecomp.")
                            .font(.caption2)
                            .foregroundColor(SA1Palette.mutedSky)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sa1Panel()
                }
                .padding(20)
            }

            Sonic06BottomDescriptionBar(
                text: "Su Feather entra in EdgyiOS e tocca Apri in alto a destra · Su LiveContainer usa rilevamento automatico o Esporta."
            )
        }
        .onAppear {
            store.autoDetectLiveContainerEdgyiOS()
        }
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            store.handleFolderImporterResult(result)
        }
    }
}

// MARK: - STEP 3: EDGYIOS MENU (2 MAIN OPTIONS + 1 SINGLE BASE RESTORE BUTTON)

struct Sonic06HubScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var selectedIndex: Int = 0
    @State private var confirmRestore = false

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: "EDGYIOS MENU · 3/3")

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Button {
                            SA1Feedback.move()
                            store.flowStep = .folderSelect
                        } label: {
                            Label("Cambia Cartella", systemImage: "folder")
                                .font(.caption.weight(.bold))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        Spacer()
                        Text("\(store.mods.filter(\.enabled).count)/\(store.mods.count) mod attive")
                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                            .foregroundColor(SA1Palette.mutedSky)
                    }

                    EdgyLogoHeaderCard(subtitle: store.resolvedModsPathDisplay)

                    HStack(spacing: 8) {
                        Image(systemName: store.isWriteVerified ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(store.isWriteVerified ? SA1Palette.emerald : .yellow)
                        Text(store.isWriteVerified
                             ? "Scrittura su disco verificata (\(store.detectedSentinels.isEmpty ? "cartella ShadowRecomp pronta" : store.detectedSentinels.prefix(2).joined(separator: " · ")))"
                             : "Verifica scrittura non confermata — riseleziona la cartella.")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sa1Panel()

                    // STRICTLY TWO MAIN OPTIONS
                    VStack(spacing: 10) {
                        Sonic06MenuRowButton(title: "MOD INSTALLATE", isHighlighted: selectedIndex == 0) {
                            selectedIndex = 0
                            SA1Feedback.confirm()
                            store.flowStep = .installedMods
                        }

                        Sonic06MenuRowButton(title: "CATALOGO MOD", isHighlighted: selectedIndex == 1) {
                            selectedIndex = 1
                            SA1Feedback.confirm()
                            store.flowStep = .catalog
                        }
                    }

                    // SINGLE BASE RESTORE BUTTON (No separate backup menu or list!)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Backup di ripristino unico")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                        Text("Riporta EdgyiOS alla versione base pulita rimuovendo mod e cheat. Potrai riscaricarli in qualsiasi momento.")
                            .font(.caption2)
                            .foregroundColor(SA1Palette.mutedSky)

                        Button(role: .destructive) {
                            SA1Feedback.move()
                            confirmRestore = true
                        } label: {
                            Label("Ripristina Versione Base", systemImage: "arrow.counterclockwise")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(SA1Palette.crimson)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sa1Panel()
                    .padding(.top, 6)
                }
                .padding(20)
            }

            Sonic06BottomDescriptionBar(
                text: selectedIndex == 0
                    ? "Mod Installate: Gestisci, attiva, riordina, salva le mod e gli eventuali codici di EdgyiOS."
                    : "Catalogo Mod: Sfoglia GameBanana (inclusa Reloaded 741459) e scarica con avanzamento in percentuale."
            )
        }
        .confirmationDialog(
            "Ripristinare EdgyiOS alla versione base?",
            isPresented: $confirmRestore,
            titleVisibility: .visible
        ) {
            Button("Conferma Ripristino Base", role: .destructive) {
                store.restoreBaseVersion()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Tutte le mod installate e i cheat attivi verranno rimossi per tornare alla versione pulita.")
        }
    }
}

// MARK: - SUB-VIEW A: INSTALLED MODS (+ Collapsible Codes + Save + Single Base Restore)

struct InstalledModsScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var showModImporter = false
    @State private var showCodes = false
    @State private var confirmRestore = false

    var body: some View {
        VStack(spacing: 0) {
            // Top Chrome + Crimson Navigation Strip
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 8)

            HStack(spacing: 10) {
                Button {
                    SA1Feedback.move()
                    store.flowStep = .hub
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("MENU")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                    }
                    .foregroundColor(.white)
                }

                Spacer()

                Button("CATALOGO") {
                    SA1Feedback.move()
                    store.flowStep = .catalog
                }
                .font(.caption.weight(.bold))
                .foregroundColor(SA1Palette.cyanGlow)

                Button(store.hasUnsavedChanges ? "SALVA*" : "SALVA") {
                    store.saveChanges()
                }
                .buttonStyle(SA1CobaltButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimson, SA1Palette.crimsonLight, SA1Palette.crimsonDark],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mod Installate (\(store.mods.filter(\.enabled).count)/\(store.mods.count))")
                                .font(.system(.title3, design: .rounded).weight(.black))
                                .foregroundColor(.white)
                            Text(store.resolvedModsPathDisplay)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        Spacer()
                        Button("Importa") {
                            showModImporter = true
                        }
                        .buttonStyle(SA1CobaltButtonStyle())
                    }

                    if store.mods.isEmpty {
                        VStack(spacing: 12) {
                            Text("Nessuna mod trovata in ShadowRecomp/mods/.")
                                .font(.subheadline)
                                .foregroundColor(SA1Palette.mutedSky)
                                .multilineTextAlignment(.center)
                            Button("Apri Catalogo Mod") {
                                store.flowStep = .catalog
                            }
                            .buttonStyle(SA1GoldButtonStyle())
                        }
                        .padding(22)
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
                                            Text("mods/\(mod.folderName) · \(mod.fileCount) file\(mod.hasModIni ? " · mod.ini ✓" : " · mod.ini mancante")")
                                                .font(.system(.caption2, design: .monospaced))
                                                .foregroundColor(SA1Palette.mutedSky)
                                            if let mid = mod.modId, !mid.isEmpty {
                                                Text("ModID: \(mid) (patch nativa attiva)")
                                                    .font(.system(.caption2, design: .monospaced).weight(.semibold))
                                                    .foregroundColor(SA1Palette.emerald)
                                            }
                                            if !mod.hasPlayableAssets {
                                                Text("Avviso: cartella senza game/ o replace.ini — riscarica la mod dal Catalogo per estrarre l'archivio.")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundColor(.yellow)
                                            }
                                        }
                                        Spacer()
                                    }

                                    HStack(spacing: 12) {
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

                    // Collapsible Real ShadowRecomp Codes (config_def.h)
                    DisclosureGroup(isExpanded: $showCodes) {
                        VStack(spacing: 8) {
                            ForEach(store.codes) { code in
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(code.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundColor(.white)
                                        Text(code.descriptionText)
                                            .font(.caption2)
                                            .foregroundColor(SA1Palette.mutedSky)
                                    }
                                    Spacer()
                                    Toggle("", isOn: Binding(
                                        get: { code.enabled },
                                        set: { _ in store.toggleCode(code.id) }
                                    ))
                                    .labelsHidden()
                                    .tint(SA1Palette.cyanGlow)
                                }
                                .padding(10)
                                .background(Color.black.opacity(0.28))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(.top, 8)
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(SA1Palette.cyanGlow)
                            Text("Cheat & Codici ShadowRecomp (\(store.codes.filter(\.enabled).count) attivi)")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(.white)
                        }
                    }
                    .tint(SA1Palette.cyanGlow)
                    .padding(14)
                    .sa1Panel()

                    if !store.mods.isEmpty {
                        Button {
                            SA1Feedback.move()
                            store.exportModsFolderNow()
                        } label: {
                            Label(
                                store.isLocalExportMode ? "Esporta cartella mods/ in EdgyiOS → ShadowRecomp" : "Esporta cartella mods/ (Copia su App File)",
                                systemImage: "square.and.arrow.up"
                            )
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(SA1Palette.electricBlue)
                    }

                    // Single Base Restore Action
                    Button(role: .destructive) {
                        confirmRestore = true
                    } label: {
                        Label("Ripristina Versione Base", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SA1Palette.crimson)
                }
                .padding(16)
            }
        }
        .fileImporter(
            isPresented: $showModImporter,
            allowedContentTypes: [.zip, .archive, .data, .folder],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                store.importLocalModURLs(urls)
            }
        }
        .confirmationDialog(
            "Ripristinare EdgyiOS alla versione base?",
            isPresented: $confirmRestore,
            titleVisibility: .visible
        ) {
            Button("Conferma Ripristino Base", role: .destructive) {
                store.restoreBaseVersion()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Rimuoverà tutte le mod e i cheat attivi tornando alla versione pulita.")
        }
    }
}

// MARK: - SUB-VIEW B: GAMEBANANA CATALOG WITH REAL 0–100% DOWNLOAD & EXTRACTION PROGRESS

struct GameBananaScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var searchText = ""
    @State private var selectedDetail: GBModDetail?

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 8)

            HStack(spacing: 10) {
                Button {
                    SA1Feedback.move()
                    store.flowStep = .hub
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("MENU")
                            .font(.system(.subheadline, design: .rounded).weight(.black))
                    }
                    .foregroundColor(.white)
                }

                Spacer()

                Button("MOD (\(store.mods.count))") {
                    SA1Feedback.move()
                    store.flowStep = .installedMods
                }
                .font(.caption.weight(.bold))
                .foregroundColor(SA1Palette.cyanGlow)

                Button(store.hasUnsavedChanges ? "SALVA*" : "SALVA") {
                    store.saveChanges()
                }
                .buttonStyle(SA1CobaltButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimson, SA1Palette.crimsonLight, SA1Palette.crimsonDark],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )

            // PINNED LIVE DOWNLOAD / EXTRACTION PERCENTAGE BAR
            if let dl = store.downloadProgress {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dl.phase.uppercased())
                                .font(.system(.caption2, design: .rounded).weight(.black))
                                .foregroundColor(dl.errorMessage != nil ? .red : (dl.isFinished ? SA1Palette.emerald : SA1Palette.cyanGlow))
                            Text(dl.modName)
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(dl.percent)%")
                            .font(.system(.title2, design: .rounded).weight(.black))
                            .foregroundColor(SA1Palette.cyanGlow)
                            .monospacedDigit()
                    }

                    ProgressView(value: dl.progress)
                        .tint(dl.errorMessage != nil ? .red : (dl.isFinished ? SA1Palette.emerald : SA1Palette.cyanGlow))

                    HStack {
                        if let err = dl.errorMessage {
                            Text(err)
                                .font(.caption2)
                                .foregroundColor(.red)
                        } else if dl.isFinished {
                            Text("Pronta! Premi SALVA per applicarla a EdgyiOS.")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(SA1Palette.emerald)
                        } else if dl.totalBytes > 0 {
                            Text("\(ModIniParser.formatBytes(dl.downloadedBytes)) / \(ModIniParser.formatBytes(dl.totalBytes)) · \(dl.filename)")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.mutedSky)
                                .lineLimit(1)
                        } else {
                            Text(dl.filename)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(SA1Palette.mutedSky)
                        }
                        Spacer()
                        if dl.isFinished {
                            Button("Chiudi") {
                                store.downloadProgress = nil
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.white)
                        }
                    }
                }
                .padding(14)
                .background(Color.black.opacity(0.85))
                .overlay(Rectangle().fill(SA1Palette.cyanGlow.opacity(0.5)).frame(height: 1), alignment: .bottom)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Catalogo Mod GameBanana")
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
                            TextField("Cerca nome, ID (741459) o link...", text: $searchText)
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

                        Text("Mostrate \(store.catalogMods.count) di \(max(store.catalogTotalCount, store.catalogMods.count)) mod · Supporto nativo .zip e .7z")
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

                                HStack(spacing: 10) {
                                    Button {
                                        Task {
                                            let detail = await store.fetchGameBananaDetail(for: mod)
                                            if let first = detail.files.first(where: { $0.isZip || $0.isSevenZip }) ?? detail.files.first {
                                                await store.downloadAndInstallGameBananaMod(summary: mod, file: first)
                                            } else {
                                                selectedDetail = detail
                                            }
                                        }
                                    } label: {
                                        if let dl = store.downloadProgress, dl.modId == mod.id, !dl.isFinished {
                                            Text("\(dl.phase) \(dl.percent)%")
                                        } else {
                                            Text("Scarica")
                                        }
                                    }
                                    .buttonStyle(SA1GoldButtonStyle())
                                    .disabled(store.isDownloadingOrExtracting)

                                    Button("Dettagli") {
                                        Task {
                                            let detail = await store.fetchGameBananaDetail(for: mod)
                                            selectedDetail = detail
                                        }
                                    }
                                    .buttonStyle(SA1CobaltButtonStyle())
                                }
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
        }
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

                    Text("File scaricabili (.zip e .7z estratti automaticamente)")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.top, 6)

                    ForEach(detail.files) { file in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(file.filename)
                                .font(.system(.caption, design: .monospaced).weight(.semibold))
                                .foregroundColor(.white)
                            Text(ModIniParser.formatBytes(Int64(file.filesize)))
                                .font(.caption2)
                                .foregroundColor(SA1Palette.mutedSky)
                            if file.isSevenZip {
                                Text("Archivio .7z: estratto nativamente con PLzmaSDK preservando mod.ini, ModID e cartella game/.")
                                    .font(.caption2)
                                    .foregroundColor(SA1Palette.cyanGlow)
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
