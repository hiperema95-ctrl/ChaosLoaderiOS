import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SA1RootContainerView: View {
    @EnvironmentObject var store: ModManagerStore
    @ObservedObject private var languageSettings = LanguageSettings.shared
    @State private var showLanguageSheet = false
    @State private var edgeSwipeProgress: CGFloat = 0

    var body: some View {
        ZStack(alignment: .leading) {
            Sonic06ChevronBackground()

            Group {
                switch store.flowStep {
                case .gameSelect:
                    Sonic06GameSelectScreen(onOpenLanguage: { showLanguageSheet = true })
                case .installedMods:
                    InstalledModsScreen(onOpenLanguage: { showLanguageSheet = true })
                case .catalog:
                    GameBananaScreen(onOpenLanguage: { showLanguageSheet = true })
                }
            }
            .id(languageSettings.selectedCode)

            if store.flowStep != .gameSelect && edgeSwipeProgress > 0.08 {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.headline.weight(.black))
                        .foregroundColor(SA1Palette.cyanGlow)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 16)
                .background(SA1Palette.abyss.opacity(0.92))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(SA1Palette.cyanGlow.opacity(0.75), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.6), radius: 8, x: 2)
                .padding(.leading, 8 + edgeSwipeProgress * 18)
                .opacity(Double(min(1.0, edgeSwipeProgress * 1.4)))
                .allowsHitTesting(false)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 24, coordinateSpace: .local)
                .onChanged { value in
                    guard store.flowStep != .gameSelect else { return }
                    if value.startLocation.x < 85
                        && value.translation.width > 12
                        && abs(value.translation.width) > abs(value.translation.height) * 1.4 {
                        edgeSwipeProgress = min(1.0, value.translation.width / 90.0)
                    }
                }
                .onEnded { value in
                    guard store.flowStep != .gameSelect else { return }
                    let shouldGoBack = value.startLocation.x < 85
                        && value.translation.width > 75
                        && abs(value.translation.width) > abs(value.translation.height) * 1.4
                    withAnimation(.easeOut(duration: 0.2)) {
                        edgeSwipeProgress = 0
                        if shouldGoBack {
                            SA1Feedback.move()
                            store.flowStep = .gameSelect
                        }
                    }
                }
        )
        .onChange(of: languageSettings.selectedCode) { _, _ in
            store.refreshLocalizedCodes()
        }
        .sheet(isPresented: $showLanguageSheet) {
            LanguageAndCreditsSheet()
        }
        .alert(L10n.savedAlertTitle, isPresented: $store.showSaveConfirmation) {
            Button(L10n.exportToGame(store.activeGame)) {
                store.exportModsFolderNow()
            }
            Button(L10n.ok, role: .cancel) {}
        } message: {
            Text(store.lastSaveSummary)
        }
        .alert(L10n.errorTitle, isPresented: Binding(
            get: { store.lastErrorAlert != nil },
            set: { if !$0 { store.lastErrorAlert = nil } }
        )) {
            Button(L10n.ok, role: .cancel) {
                store.lastErrorAlert = nil
            }
        } message: {
            Text(store.lastErrorAlert ?? "")
        }
    }
}

// MARK: - Reusable Sonic '06 Chrome Footer & Menu Components

private struct Sonic06ChromeFooter: View {
    var body: some View {
        LinearGradient(
            colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 10)
    }
}



private struct GameLogoImage: View {
    let game: ManagedGameID
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        AsyncImage(url: game.logoURL) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            default:
                ZStack {
                    SA1Palette.panelTop
                    Image(systemName: game.fallbackSystemIcon)
                        .font(.title2)
                        .foregroundColor(SA1Palette.crimsonLight)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(SA1Palette.chromeLight.opacity(0.7), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.55), radius: 8, y: 4)
    }
}

// MARK: - STEP 1: GAME SELECT (EdgyiOS & KronosiOS)

struct Sonic06GameSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore
    let onOpenLanguage: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: L10n.gameSelectHeader, onOpenLanguage: onOpenLanguage)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L10n.chooseGame)
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .tracking(1.6)
                        .foregroundColor(.white)
                        .padding(.top, 10)

                    ForEach(ModManagerStore.supportedGames) { game in
                        Button {
                            store.selectGame(game.gameId)
                        } label: {
                            HStack(spacing: 14) {
                                Text(">>>")
                                    .font(.system(.callout, design: .monospaced).weight(.black))
                                    .foregroundColor(SA1Palette.cyanGlow)

                                GameLogoImage(game: game.gameId, size: 54, cornerRadius: 12)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(game.gameId.uppercaseTitle)
                                        .font(.system(.headline, design: .rounded).weight(.black))
                                        .tracking(1.4)
                                        .foregroundColor(.white)
                                    Text(game.subtitle)
                                        .font(.caption.weight(.medium))
                                        .foregroundColor(SA1Palette.mutedSky)
                                        .lineLimit(2)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.callout.weight(.bold))
                                    .foregroundColor(SA1Palette.cyanGlow)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(
                                    colors: [Color.black.opacity(0.92), SA1Palette.abyss.opacity(0.88), SA1Palette.deepCobalt.opacity(0.55)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(SA1BevelShape(slant: 10))
                            .overlay(
                                SA1BevelShape(slant: 10)
                                    .stroke(SA1Palette.cyanGlow.opacity(0.6), lineWidth: 1.2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }

            Sonic06ChromeFooter()
        }
    }
}

// MARK: - Shared Crimson Navigation Strip (Brand + Language + Audio + Save)

private struct Sonic06SubNavBar: View {
    let activeGame: ManagedGameID
    let hasUnsavedChanges: Bool
    let onBrandTap: () -> Void
    let onOpenLanguage: () -> Void
    let onSave: () -> Void
    @ObservedObject private var bgm = SA1BackgroundMusic.shared

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 8)

            HStack(spacing: 8) {
                Button(action: onBrandTap) {
                    HStack(spacing: 8) {
                        GameLogoImage(game: activeGame, size: 28, cornerRadius: 7)
                        Text(activeGame.uppercaseTitle)
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .tracking(1.4)
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    SA1Feedback.move()
                    onOpenLanguage()
                } label: {
                    Image(systemName: "globe")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 32)
                        .background(Color.black.opacity(0.32))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    bgm.toggleMute()
                } label: {
                    Image(systemName: bgm.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 32)
                        .background(Color.black.opacity(0.32))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(hasUnsavedChanges ? L10n.saveDirty : L10n.save, action: onSave)
                    .buttonStyle(SA1CobaltButtonStyle(compact: true))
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
        }
    }
}

private struct Sonic06BottomTabBar: View {
    let activeStep: AppFlowStep
    let modCount: Int
    let onSelect: (AppFlowStep) -> Void

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [SA1Palette.chromeLight.opacity(0.6), SA1Palette.chromeDark.opacity(0.5)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 1.5)

            HStack(spacing: 0) {
                tabItem(
                    step: .installedMods,
                    icon: "square.stack.3d.up.fill",
                    title: modCount > 0 ? "\(L10n.installedModsMenu) (\(modCount))" : L10n.installedModsMenu
                )

                tabItem(
                    step: .catalog,
                    icon: "globe",
                    title: L10n.modCatalogMenu
                )
            }
            .background(SA1Palette.abyss.opacity(0.96))
        }
    }

    private func tabItem(step: AppFlowStep, icon: String, title: String) -> some View {
        let isSelected = activeStep == step
        return Button {
            if !isSelected {
                SA1Feedback.move()
                onSelect(step)
            }
        } label: {
            VStack(spacing: 4) {
                Rectangle()
                    .fill(isSelected ? SA1Palette.cyanGlow : Color.clear)
                    .frame(height: 2.5)
                    .shadow(color: isSelected ? SA1Palette.cyanGlow.opacity(0.85) : .clear, radius: 4)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(isSelected ? SA1Palette.cyanGlow : SA1Palette.mutedSky.opacity(0.75))
                    .padding(.top, 5)

                Text(title)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(0.5)
                    .foregroundColor(isSelected ? SA1Palette.cyanGlow : SA1Palette.mutedSky.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.bottom, 8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - SUB-VIEW A: INSTALLED MODS (Direct Delete per Mod, Collapsible Codes, Export to EdgyiOS)

struct InstalledModsScreen: View {
    @EnvironmentObject var store: ModManagerStore
    let onOpenLanguage: () -> Void
    @State private var showModImporter = false
    @State private var showCodes = false
    @State private var configuringMod: InstalledModRecord?

    private var enabledModCount: Int {
        store.mods.filter(\.enabled).count
    }

    private var enabledCodeCount: Int {
        store.codes.filter(\.enabled).count
    }

    var body: some View {
        VStack(spacing: 0) {
            Sonic06SubNavBar(
                activeGame: store.activeGame,
                hasUnsavedChanges: store.hasUnsavedChanges,
                onBrandTap: {
                    SA1Feedback.move()
                    store.flowStep = .gameSelect
                },
                onOpenLanguage: onOpenLanguage,
                onSave: {
                    store.saveChanges()
                }
            )

            if !store.downloadQueue.isEmpty {
                GameBananaDownloadQueueBanner(
                    items: store.downloadQueue,
                    summary: store.aggregateDownloadSummary,
                    onPause: { store.pauseDownload(id: $0) },
                    onResumeOrStart: { store.resumeOrStartDownload(id: $0) },
                    onRemove: { store.removeDownload(id: $0) },
                    onClearFinished: { store.clearFinishedDownloads() }
                )
            }

            if store.hasUnsavedChanges {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.yellow)
                    Text(L10n.unsavedChangesPending)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Spacer(minLength: 6)
                    Button(L10n.undoChangesBtn) {
                        store.discardUnsavedChanges()
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundColor(SA1Palette.cyanGlow)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(SA1Palette.cyanGlow.opacity(0.5), lineWidth: 1)
                    )
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(SA1Palette.deepCobalt.opacity(0.95))
                .overlay(Rectangle().fill(SA1Palette.cyanGlow.opacity(0.35)).frame(height: 1), alignment: .bottom)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerSection
                    modsListSection
                    if !store.codes.isEmpty {
                        codesSection
                    }
                }
                .padding(16)
            }

            Sonic06BottomTabBar(
                activeStep: .installedMods,
                modCount: store.mods.count
            ) { next in
                store.flowStep = next
            }
        }
        .sheet(item: $configuringMod) { mod in
            ModConfigSheet(mod: mod)
                .environmentObject(store)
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
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.installedModsTitle(enabled: enabledModCount, total: store.mods.count))
                    .font(.system(.title3, design: .rounded).weight(.black))
                    .foregroundColor(.white)
                Text(L10n.installedModsSubtitle)
                    .font(.caption2)
                    .foregroundColor(SA1Palette.mutedSky)
            }
            Spacer()
            Button(L10n.importBtn) {
                showModImporter = true
            }
            .buttonStyle(SA1CobaltButtonStyle(compact: true))
        }
    }

    @ViewBuilder
    private var modsListSection: some View {
        if store.mods.isEmpty {
            VStack(spacing: 12) {
                Text(L10n.noModsInstalled)
                    .font(.subheadline)
                    .foregroundColor(SA1Palette.mutedSky)
                    .multilineTextAlignment(.center)
                Button(L10n.openCatalogBtn) {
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
                    InstalledModRowCard(
                        mod: mod,
                        canMoveUp: idx > 0,
                        canMoveDown: idx < store.mods.count - 1,
                        onToggle: { store.toggleMod(mod.folderName) },
                        onMoveUp: { store.moveMod(mod.folderName, up: true) },
                        onMoveDown: { store.moveMod(mod.folderName, up: false) },
                        onConfigure: mod.hasConfigSchema ? { configuringMod = mod } : nil,
                        onRemove: { store.removeMod(mod.folderName) }
                    )
                }
            }
        }
    }

    private var codesSection: some View {
        DisclosureGroup(isExpanded: $showCodes) {
            VStack(spacing: 8) {
                ForEach(store.codes) { code in
                    ShadowCodeRow(code: code) {
                        store.toggleCode(code.id)
                    }
                }
            }
            .padding(.top, 8)
        } label: {
            HStack {
                Image(systemName: "slider.horizontal.3")
                    .foregroundColor(SA1Palette.cyanGlow)
                Text(L10n.codesSectionTitle(enabledCodeCount))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
            }
        }
        .tint(SA1Palette.cyanGlow)
        .padding(14)
        .sa1Panel()
    }
}

private struct InstalledModRowCard: View {
    let mod: InstalledModRecord
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onToggle: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onConfigure: (() -> Void)?
    let onRemove: () -> Void

    private var folderSummary: String {
        let iniState = mod.hasModIni ? L10n.modIniOk : L10n.modIniMissing
        return "mods/\(mod.folderName) · \(L10n.filesCount(mod.fileCount)) · \(iniState)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Button(action: onToggle) {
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
                    Text(folderSummary)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundColor(SA1Palette.mutedSky)
                    if let mid = mod.modId, !mid.isEmpty {
                        Text(L10n.modIdNativePatch(mid))
                            .font(.system(.caption2, design: .monospaced).weight(.semibold))
                            .foregroundColor(SA1Palette.emerald)
                    }
                    if !mod.hasPlayableAssets {
                        Text(L10n.missingAssetsWarning)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.yellow)
                    }
                }
                Spacer()
            }

            HStack(spacing: 12) {
                Button(action: onMoveUp) {
                    Label(L10n.moveUp, systemImage: "arrow.up")
                        .font(.caption.weight(.semibold))
                }
                .disabled(!canMoveUp)

                Button(action: onMoveDown) {
                    Label(L10n.moveDown, systemImage: "arrow.down")
                        .font(.caption.weight(.semibold))
                }
                .disabled(!canMoveDown)

                if let onConfigure = onConfigure {
                    Button(action: onConfigure) {
                        Label(L10n.configureBtn, systemImage: "slider.horizontal.3")
                            .font(.caption.weight(.bold))
                            .foregroundColor(SA1Palette.cyanGlow)
                    }
                }

                Spacer()

                Button(role: .destructive, action: onRemove) {
                    Label(L10n.remove, systemImage: "trash")
                        .font(.caption.weight(.semibold))
                }
            }
            .foregroundColor(.white.opacity(0.88))
        }
        .padding(14)
        .sa1Panel()
    }
}

private struct ModConfigSheet: View {
    @EnvironmentObject var store: ModManagerStore
    @Environment(\.dismiss) private var dismiss
    let mod: InstalledModRecord

    @State private var schema: ModConfigSchema?
    @State private var draftValues: [String: [String: String]] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mod.name)
                            .font(.system(.title3, design: .rounded).weight(.black))
                            .foregroundColor(.white)
                        Text("mods/\(mod.folderName)/configschema.xml")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundColor(SA1Palette.cyanGlow)
                    }

                    if let schema = schema {
                        ForEach(schema.groups) { group in
                            VStack(alignment: .leading, spacing: 12) {
                                Text(group.display)
                                    .font(.headline.weight(.bold))
                                    .foregroundColor(SA1Palette.cyanGlow)

                                ForEach(group.properties) { prop in
                                    propertyControl(schema: schema, group: group, prop: prop)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .sa1Panel()
                        }

                        HStack(spacing: 12) {
                            Button {
                                SA1Feedback.move()
                                draftValues = schema.defaultValuesMap()
                            } label: {
                                Text(L10n.resetDefaultsBtn)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SA1CobaltButtonStyle())

                            Button {
                                store.stageModConfig(folderName: mod.folderName, values: draftValues)
                                dismiss()
                            } label: {
                                Text(L10n.applyConfigBtn)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SA1GoldButtonStyle())
                        }
                        .padding(.top, 4)
                    } else {
                        Text(L10n.detailsUnavailable)
                            .font(.subheadline)
                            .foregroundColor(SA1Palette.mutedSky)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .sa1Panel()
                    }
                }
                .padding(18)
            }
            .background(SA1Palette.abyss.ignoresSafeArea())
            .navigationTitle(L10n.configureModTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.close) {
                        dismiss()
                    }
                    .foregroundColor(SA1Palette.cyanGlow)
                }
            }
            .onAppear {
                if let loaded = store.loadModConfigSchema(for: mod.folderName) {
                    schema = loaded
                    draftValues = store.loadModConfigValues(for: mod.folderName, schema: loaded)
                }
            }
        }
    }

    private func valueBinding(group: ModConfigGroup, prop: ModConfigProperty) -> Binding<String> {
        Binding(
            get: { draftValues[group.name]?[prop.name] ?? prop.defaultValue },
            set: { newVal in
                var g = draftValues[group.name] ?? [:]
                g[prop.name] = newVal
                draftValues[group.name] = g
            }
        )
    }

    @ViewBuilder
    private func propertyControl(schema: ModConfigSchema, group: ModConfigGroup, prop: ModConfigProperty) -> some View {
        let lowerType = prop.type.lowercased()
        let binding = valueBinding(group: group, prop: prop)

        VStack(alignment: .leading, spacing: 6) {
            if let enumDef = schema.enumDefinition(for: prop.type), !enumDef.members.isEmpty {
                HStack(spacing: 10) {
                    Text(prop.display)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Picker(prop.display, selection: binding) {
                        ForEach(enumDef.members) { member in
                            Text(member.display).tag(member.name)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(SA1Palette.cyanGlow)
                }
            } else if lowerType == "bool" {
                Toggle(isOn: Binding(
                    get: {
                        let v = binding.wrappedValue.lowercased()
                        return v == "true" || v == "1" || v == "yes"
                    },
                    set: { isOn in
                        binding.wrappedValue = isOn ? "True" : "False"
                    }
                )) {
                    Text(prop.display)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                }
                .tint(SA1Palette.cyanGlow)
            } else if (lowerType == "int" || lowerType == "float" || lowerType == "double"),
                      let minV = prop.minValue, let maxV = prop.maxValue, maxV > minV {
                let isInt = (lowerType == "int")
                let numericBinding = Binding<Double>(
                    get: { Double(binding.wrappedValue) ?? Double(prop.defaultValue) ?? minV },
                    set: { val in
                        if isInt {
                            binding.wrappedValue = String(Int(val.rounded()))
                        } else {
                            binding.wrappedValue = String(format: "%.2f", val)
                        }
                    }
                )
                HStack {
                    Text(prop.display)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Text(binding.wrappedValue)
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundColor(SA1Palette.cyanGlow)
                }
                Slider(value: numericBinding, in: minV...maxV, step: isInt ? 1 : (maxV - minV) / 100.0)
                    .tint(SA1Palette.cyanGlow)
            } else {
                Text(prop.display)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                TextField(prop.defaultValue, text: binding)
                    .textFieldStyle(.roundedBorder)
            }

            if !prop.helpText.isEmpty {
                Text(prop.helpText)
                    .font(.caption2)
                    .foregroundColor(SA1Palette.mutedSky)
            }
        }
        .padding(10)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct ShadowCodeRow: View {
    let code: ShadowCodeRecord
    let onToggle: () -> Void

    var body: some View {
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
                set: { _ in onToggle() }
            ))
            .labelsHidden()
            .tint(SA1Palette.cyanGlow)
        }
        .padding(10)
        .background(Color.black.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - SUB-VIEW B: GAMEBANANA CATALOG WITH STABLE DETAIL SHEET & SCREENSHOT PREVIEWS

struct GameBananaScreen: View {
    @EnvironmentObject var store: ModManagerStore
    let onOpenLanguage: () -> Void
    @State private var searchText = ""
    @State private var selectedDetail: GBModDetail?

    var body: some View {
        VStack(spacing: 0) {
            Sonic06SubNavBar(
                activeGame: store.activeGame,
                hasUnsavedChanges: store.hasUnsavedChanges,
                onBrandTap: {
                    SA1Feedback.move()
                    store.flowStep = .gameSelect
                },
                onOpenLanguage: onOpenLanguage,
                onSave: {
                    store.saveChanges()
                }
            )

            if !store.downloadQueue.isEmpty {
                GameBananaDownloadQueueBanner(
                    items: store.downloadQueue,
                    summary: store.aggregateDownloadSummary,
                    onPause: { store.pauseDownload(id: $0) },
                    onResumeOrStart: { store.resumeOrStartDownload(id: $0) },
                    onRemove: { store.removeDownload(id: $0) },
                    onClearFinished: { store.clearFinishedDownloads() }
                )
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    searchFiltersPanel
                    catalogContentSection
                }
                .padding(16)
            }

            Sonic06BottomTabBar(
                activeStep: .catalog,
                modCount: store.mods.count
            ) { next in
                store.flowStep = next
            }
        }
        .task(id: store.activeGame) {
            if store.catalogMods.isEmpty {
                await store.fetchGameBananaCatalog(page: 1, append: false)
            }
        }
        // Uses GBModDetail's stable `id` (summary.id) directly — never recreates UUID() on download ticks!
        .sheet(item: $selectedDetail) { detail in
            ModDetailSheet(
                detail: detail
            ) { file in
                selectedDetail = nil
                store.enqueueGameBananaMod(summary: detail.summary, file: file)
            }
        }
    }

    private var searchFiltersPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.catalogTitle)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundColor(.white)

            Picker("Sort", selection: $store.catalogSort) {
                Text(L10n.sortMostDownloaded).tag("Generic_MostDownloaded")
                Text(L10n.sortMostLiked).tag("Generic_MostLiked")
                Text(L10n.sortNewest).tag("Generic_Newest")
            }
            .pickerStyle(.segmented)
            .onChange(of: store.catalogSort) { _, _ in
                Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
            }

            HStack(spacing: 8) {
                TextField(L10n.searchPlaceholder, text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.search)
                    .onSubmit {
                        Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                    }
                Button(L10n.searchBtn) {
                    Task { await store.fetchGameBananaCatalog(search: searchText, page: 1, append: false) }
                }
                .buttonStyle(SA1GoldButtonStyle())
            }

            Text(L10n.catalogCountSummary(shown: store.catalogMods.count, total: max(store.catalogTotalCount, store.catalogMods.count)))
                .font(.caption2)
                .foregroundColor(SA1Palette.mutedSky)
        }
        .padding(16)
        .sa1Panel()
    }

    @ViewBuilder
    private var catalogContentSection: some View {
        if store.isLoadingCatalog && store.catalogMods.isEmpty {
            ProgressView(L10n.loadingCatalog)
                .tint(SA1Palette.cyanGlow)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(30)
        } else {
            ForEach(store.catalogMods) { mod in
                GameBananaCatalogRowCard(
                    mod: mod,
                    queueItem: store.queueItem(forModId: mod.id),
                    onDownload: { startQuickDownload(for: mod) },
                    onDetails: { loadModDetails(for: mod) }
                )
            }

            if !store.catalogIsComplete {
                Button(L10n.loadMoreMods) {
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

    private func startQuickDownload(for mod: GBModSummary) {
        if let existing = store.queueItem(forModId: mod.id), !existing.isFinished {
            if existing.status == .paused || existing.status == .queued {
                store.resumeOrStartDownload(id: existing.id)
            }
            return
        }
        Task {
            let detail = await store.fetchGameBananaDetail(for: mod)
            if let first = detail.files.first(where: { $0.isZip || $0.isSevenZip || $0.isRar }) ?? detail.files.first {
                store.enqueueGameBananaMod(summary: mod, file: first)
            } else {
                selectedDetail = detail
            }
        }
    }

    private func loadModDetails(for mod: GBModSummary) {
        Task {
            let fetched = await store.fetchGameBananaDetail(for: mod)
            selectedDetail = fetched
        }
    }
}

private struct GameBananaDownloadQueueBanner: View {
    let items: [DownloadQueueItem]
    let summary: DownloadAggregateSummary?
    let onPause: (UUID) -> Void
    let onResumeOrStart: (UUID) -> Void
    let onRemove: (UUID) -> Void
    let onClearFinished: () -> Void

    private var hasFinishedItems: Bool {
        items.contains { $0.isFinished }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let summary = summary, items.count > 1 {
                HStack(spacing: 8) {
                    Image(systemName: summary.isAllPaused ? "pause.circle.fill" : "arrow.down.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundColor(summary.isAllPaused ? .yellow : SA1Palette.cyanGlow)
                    Text(L10n.downloadQueueHeader(items.count))
                        .font(.system(.caption, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                    Spacer()
                    if summary.totalBytesPerSecond > 0 {
                        Text(ModIniParser.formatSpeed(summary.totalBytesPerSecond))
                            .font(.system(.caption2, design: .monospaced).weight(.bold))
                            .foregroundColor(SA1Palette.cyanGlow)
                            .monospacedDigit()
                    }
                    Text("\(L10n.averageProgressLabel) \(summary.averagePercent)%")
                        .font(.system(.caption, design: .rounded).weight(.black))
                        .foregroundColor(summary.isAllFinished ? SA1Palette.emerald : SA1Palette.cyanGlow)
                        .monospacedDigit()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.10))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    if hasFinishedItems {
                        Button(L10n.clearFinishedBtn, action: onClearFinished)
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }

                ProgressView(value: summary.averageProgress)
                    .tint(summary.isAllPaused ? .yellow : (summary.isAllFinished ? SA1Palette.emerald : SA1Palette.cyanGlow))
            }

            if items.count > 2 {
                ScrollView {
                    queueRows
                }
                .frame(maxHeight: 220)
            } else {
                queueRows
            }
        }
        .padding(12)
        .background(Color.black.opacity(0.88))
        .overlay(Rectangle().fill(SA1Palette.cyanGlow.opacity(0.5)).frame(height: 1), alignment: .bottom)
    }

    private var queueRows: some View {
        VStack(spacing: 8) {
            ForEach(items) { item in
                queueRow(item)
            }
        }
    }

    private func accentColor(for item: DownloadQueueItem) -> Color {
        switch item.status {
        case .failed: return .red
        case .completed: return SA1Palette.emerald
        case .paused: return .yellow
        case .queued: return SA1Palette.mutedSky
        case .downloading, .extracting: return SA1Palette.cyanGlow
        }
    }

    private func queueRow(_ item: DownloadQueueItem) -> some View {
        let color = accentColor(for: item)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.phase.uppercased())
                        .font(.system(.caption2, design: .rounded).weight(.black))
                        .foregroundColor(color)
                    Text(item.summary.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(item.percent)%")
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .foregroundColor(color)
                        .monospacedDigit()
                    if item.status == .downloading && item.bytesPerSecond > 0 {
                        Text(ModIniParser.formatSpeed(item.bytesPerSecond))
                            .font(.system(.caption2, design: .monospaced).weight(.bold))
                            .foregroundColor(SA1Palette.cyanGlow.opacity(0.95))
                            .monospacedDigit()
                    }
                }
            }

            ProgressView(value: item.progress)
                .tint(color)

            HStack(spacing: 6) {
                rowSubtitle(item)
                Spacer(minLength: 4)

                switch item.status {
                case .downloading:
                    Button {
                        onPause(item.id)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "pause.fill")
                                .font(.caption2)
                            Text(L10n.pauseBtn)
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundColor(.black)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.yellow.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onRemove(item.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.black))
                            .foregroundColor(.white)
                            .frame(width: 26, height: 24)
                            .background(SA1Palette.crimsonLight.opacity(0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                case .extracting:
                    Button {
                        onRemove(item.id)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption2)
                            Text(L10n.cancelDownloadBtn)
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(SA1Palette.crimsonLight.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                case .queued:
                    Button {
                        onResumeOrStart(item.id)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "play.fill")
                                .font(.caption2)
                            Text(L10n.startNowBtn)
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(SA1Palette.royalBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onRemove(item.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.black))
                            .foregroundColor(.white)
                            .frame(width: 26, height: 24)
                            .background(SA1Palette.crimsonLight.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                case .paused:
                    Button {
                        onResumeOrStart(item.id)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "play.fill")
                                .font(.caption2)
                            Text(L10n.resumeBtn)
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(SA1Palette.emerald.opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onRemove(item.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.black))
                            .foregroundColor(.white)
                            .frame(width: 26, height: 24)
                            .background(SA1Palette.crimsonLight.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                case .completed, .failed:
                    Button(L10n.close) {
                        onRemove(item.id)
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
        }
        .padding(10)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(color.opacity(0.32), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func rowSubtitle(_ item: DownloadQueueItem) -> some View {
        if let err = item.errorMessage {
            Text(err)
                .font(.caption2)
                .foregroundColor(.red)
                .lineLimit(1)
        } else if item.status == .completed {
            Text(L10n.readySaveExportBanner(for: item.targetGame))
                .font(.caption2.weight(.semibold))
                .foregroundColor(SA1Palette.emerald)
                .lineLimit(1)
        } else if item.totalBytes > 0 {
            let downloaded = ModIniParser.formatBytes(item.downloadedBytes)
            let total = ModIniParser.formatBytes(item.totalBytes)
            Text("\(downloaded) / \(total) · \(item.file.filename)")
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(SA1Palette.mutedSky)
                .lineLimit(1)
        } else {
            Text(item.file.filename)
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(SA1Palette.mutedSky)
                .lineLimit(1)
        }
    }
}

private struct GameBananaCatalogRowCard: View {
    let mod: GBModSummary
    let queueItem: DownloadQueueItem?
    let onDownload: () -> Void
    let onDetails: () -> Void

    private var downloadLabel: String {
        guard let item = queueItem, !item.isFinished else {
            return L10n.downloadBtn
        }
        switch item.status {
        case .downloading, .extracting:
            return "\(item.percent)%"
        case .queued:
            return L10n.phaseQueued
        case .paused:
            return L10n.resumeBtn
        case .completed, .failed:
            return L10n.downloadBtn
        }
    }

    private var isActivelyRunningForThisMod: Bool {
        guard let item = queueItem else { return false }
        return item.isActiveTransfer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                if let thumb = mod.thumbnailUrl, let url = URL(string: thumb) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        default:
                            ZStack {
                                SA1Palette.abyss
                                Image(systemName: "photo")
                                    .foregroundColor(SA1Palette.mutedSky.opacity(0.5))
                            }
                        }
                    }
                    .frame(width: 76, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(SA1Palette.borderSky, lineWidth: 1)
                    )
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(mod.name)
                        .font(.headline)
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Text("\(mod.author) · \(mod.category) · ID \(mod.id) · ♥ \(mod.likes)")
                        .font(.caption)
                        .foregroundColor(SA1Palette.mutedSky)
                        .lineLimit(2)
                }
            }

            HStack(spacing: 12) {
                Button(action: onDownload) {
                    Text(downloadLabel)
                        .id(downloadLabel)
                        .frame(maxWidth: .infinity)
                        .transaction { $0.animation = nil }
                }
                .buttonStyle(SA1GoldButtonStyle())
                .disabled(isActivelyRunningForThisMod)

                Button(action: onDetails) {
                    Text(L10n.detailsBtn)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SA1CobaltButtonStyle())
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sa1Panel()
    }
}

private struct ModScreenshotsCarousel: View {
    let screenshots: [String]
    @State private var currentIndex: Int = 0

    var body: some View {
        if !screenshots.isEmpty {
            ZStack(alignment: .bottomTrailing) {
                TabView(selection: $currentIndex) {
                    ForEach(Array(screenshots.enumerated()), id: \.offset) { idx, urlString in
                        screenshotSlide(urlString: urlString)
                            .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: screenshots.count > 1 ? .automatic : .never))
                .frame(height: 215)
                .background(Color.black.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(SA1Palette.borderSky, lineWidth: 1)
                )

                if screenshots.count > 1 {
                    Text("\(currentIndex + 1) / \(screenshots.count)")
                        .font(.system(.caption2, design: .monospaced).weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(10)
                }
            }
        }
    }

    @ViewBuilder
    private func screenshotSlide(urlString: String) -> some View {
        if let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                case .failure:
                    VStack(spacing: 6) {
                        Image(systemName: "photo.trianglebadge.exclamationmark")
                            .font(.title2)
                            .foregroundColor(SA1Palette.mutedSky)
                        Text(L10n.previewUnavailable)
                            .font(.caption2)
                            .foregroundColor(SA1Palette.mutedSky)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                default:
                    ProgressView()
                        .tint(SA1Palette.cyanGlow)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

private struct ModDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let detail: GBModDetail
    let onInstallFile: (GBModFile) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ModScreenshotsCarousel(screenshots: detail.screenshots)

                    Text(detail.summary.name)
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                    Text("\(detail.summary.author) · \(detail.summary.category) · ID \(detail.summary.id)")
                        .font(.caption)
                        .foregroundColor(SA1Palette.cyanGlow)
                    Text(detail.descriptionText.prefix(700))
                        .font(.subheadline)
                        .foregroundColor(SA1Palette.mutedSky)

                    Text(L10n.downloadableFilesHeader)
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.top, 6)

                    ForEach(detail.files) { file in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(file.filename)
                                .font(.system(.caption, design: .monospaced).weight(.semibold))
                                .foregroundColor(.white)
                            Text(ModIniParser.formatBytes(Int64(file.filesize)))
                                .font(.caption2)
                                .foregroundColor(SA1Palette.mutedSky)
                            if file.isSevenZip {
                                Text(L10n.sevenZipNote)
                                    .font(.caption2)
                                    .foregroundColor(SA1Palette.cyanGlow)
                            } else if file.isRar {
                                Text(L10n.rarNote)
                                    .font(.caption2)
                                    .foregroundColor(SA1Palette.cyanGlow)
                            }
                            Button {
                                onInstallFile(file)
                            } label: {
                                Text(L10n.downloadAndInstallBtn)
                                    .frame(maxWidth: .infinity)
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
            .navigationTitle(L10n.modDetailsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.close) {
                        dismiss()
                    }
                    .foregroundColor(SA1Palette.cyanGlow)
                }
            }
        }
    }
}

// MARK: - Language Selector & Project Credits Sheet

private struct LanguageAndCreditsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var languageSettings = LanguageSettings.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(spacing: 8) {
                        languageOptionRow(
                            code: "auto",
                            flag: "🌐",
                            label: L10n.languageAuto,
                            subtitle: AppLanguage.systemDefault.nativeDisplayName
                        )

                        ForEach(AppLanguage.allCases) { lang in
                            languageOptionRow(
                                code: lang.rawValue,
                                flag: lang.flagEmoji,
                                label: lang.nativeDisplayName,
                                subtitle: nil
                            )
                        }
                    }
                    .padding(14)
                    .sa1Panel()
                }
                .padding(16)
            }
            .background(SA1Palette.abyss.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    NavigationLink {
                        DiagnosticLogsView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.title3.weight(.bold))
                                .foregroundColor(SA1Palette.emerald)
                            Text(L10n.diagnosticLogsBtn)
                                .font(.headline.weight(.bold))
                                .foregroundColor(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sa1Panel()
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        ProjectCreditsView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .font(.title3.weight(.bold))
                                .foregroundColor(SA1Palette.cyanGlow)
                            Text(L10n.creditsBtn)
                                .font(.headline.weight(.bold))
                                .foregroundColor(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sa1Panel()
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .background(SA1Palette.abyss.opacity(0.96))
            }
            .navigationTitle(L10n.languageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.close) {
                        dismiss()
                    }
                    .foregroundColor(SA1Palette.cyanGlow)
                }
            }
        }
    }

    private func languageOptionRow(code: String, flag: String, label: String, subtitle: String?) -> some View {
        let isSelected = languageSettings.selectedCode == code
        return Button {
            SA1Feedback.move()
            languageSettings.select(code)
        } label: {
            HStack(spacing: 12) {
                Text(flag)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.caption2)
                            .foregroundColor(SA1Palette.mutedSky)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.body.weight(.bold))
                        .foregroundColor(SA1Palette.emerald)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isSelected ? SA1Palette.deepCobalt.opacity(0.65) : Color.black.opacity(0.24))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isSelected ? SA1Palette.cyanGlow.opacity(0.65) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DiagnosticLogsView: View {
    @ObservedObject private var languageSettings = LanguageSettings.shared
    @State private var logText: String = ""
    @State private var fileSize: String = "0 B"
    @State private var copiedRecently: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(AppDiagnosticLogger.fileName)
                    .font(.system(.subheadline, design: .monospaced).weight(.bold))
                    .foregroundColor(SA1Palette.cyanGlow)
                Spacer()
                Text(fileSize)
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .foregroundColor(SA1Palette.emerald)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sa1Panel()

            ShareLink(item: AppDiagnosticLogger.shared.logFileURL) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text(L10n.shareLogBtn)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(SA1GoldButtonStyle())

            HStack(spacing: 8) {
                Button {
                    UIPasteboard.general.string = logText
                    SA1Feedback.confirm()
                    copiedRecently = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        copiedRecently = false
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copiedRecently ? "checkmark" : "doc.on.doc")
                        Text(copiedRecently ? L10n.copiedLogBtn : L10n.copyLogBtn)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(SA1CobaltButtonStyle(compact: true))

                Button {
                    SA1Feedback.move()
                    reloadLog()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                        Text(L10n.refreshLogBtn)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(SA1CobaltButtonStyle(compact: true))

                Button {
                    SA1Feedback.move()
                    AppDiagnosticLogger.shared.clearLog()
                    reloadLog()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trash")
                        Text(L10n.clearFinishedBtn)
                    }
                }
                .font(.caption.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .frame(minHeight: 38)
                .background(Color.red.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.red.opacity(0.65), lineWidth: 1)
                )
            }

            ScrollViewReader { proxy in
                ScrollView([.vertical, .horizontal]) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(logText.isEmpty ? L10n.emptyLogPlaceholder : logText)
                            .font(.system(size: 11, weight: .regular, design: .monospaced))
                            .foregroundColor(SA1Palette.chromeLight)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear
                            .frame(height: 1)
                            .id("log-bottom")
                    }
                    .padding(12)
                }
                .background(Color.black.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(SA1Palette.borderSky, lineWidth: 1)
                )
                .onChange(of: logText) { _, _ in
                    proxy.scrollTo("log-bottom", anchor: .bottom)
                }
                .onAppear {
                    reloadLog()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        proxy.scrollTo("log-bottom", anchor: .bottom)
                    }
                }
            }
        }
        .padding(16)
        .id(languageSettings.selectedCode)
        .background(SA1Palette.abyss.ignoresSafeArea())
        .navigationTitle(L10n.diagnosticLogsBtn)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func reloadLog() {
        logText = AppDiagnosticLogger.shared.readLogText()
        fileSize = AppDiagnosticLogger.shared.fileSizeDescription()
    }
}

private struct ProjectCreditsView: View {
    @ObservedObject private var languageSettings = LanguageSettings.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 38))
                        .foregroundColor(SA1Palette.emerald)
                    Text("ChaosLoaderiOS")
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                    Text("v1.1.0 · com.hiperema.chaosloader.ios")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(SA1Palette.cyanGlow)
                }
                .frame(maxWidth: .infinity)
                .padding(18)
                .sa1Panel()

                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.creditsHowBuiltTitle)
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)
                    Text(L10n.creditsHowBuiltBody)
                        .font(.subheadline)
                        .foregroundColor(SA1Palette.mutedSky)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.creditsReposTitle)
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)
                    creditItem(title: "hiperema / EdgyiOS", detail: L10n.creditsRepoEdgyiOS)
                    creditItem(title: "hiperema / KronosiOS", detail: L10n.creditsRepoKronosiOS)
                    creditItem(title: "FoxWorkshop / ShadowRecomp", detail: L10n.creditsRepoShadowRecomp)
                    creditItem(title: "sonicnext-dev / MarathonRecomp", detail: L10n.creditsRepoMarathonRecomp)
                    creditItem(title: "X-Hax / SA-Mod-Manager", detail: L10n.creditsRepoSAModManager)
                    creditItem(title: "XITRIX / iTorrent", detail: L10n.creditsRepoITorrent)
                    creditItem(title: "GameBanana API v11", detail: L10n.creditsRepoGameBanana)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.creditsLibrariesTitle)
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)
                    creditItem(title: "OlehKulykov / PLzmaSDK", detail: L10n.creditsLibPlzma)
                    creditItem(title: "mtgto / Unrar.swift (RARLAB)", detail: L10n.creditsLibUnrar)
                    creditItem(title: "SwiftUI · ActivityKit · WidgetKit", detail: L10n.creditsLibAppleFrameworks)
                    creditItem(title: "Google Flow Music · Google AI Studio · XcodeGen", detail: L10n.creditsLibBuildTools)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sa1Panel()

                Text(L10n.creditsFooter)
                    .font(.system(.headline, design: .rounded).weight(.black))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .sa1Panel()
            }
            .padding(16)
            .id(languageSettings.selectedCode)
        }
        .background(SA1Palette.abyss.ignoresSafeArea())
        .navigationTitle(L10n.creditsTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func creditItem(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(.subheadline, design: .monospaced).weight(.bold))
                .foregroundColor(SA1Palette.cyanGlow)
            Text(detail)
                .font(.caption)
                .foregroundColor(SA1Palette.mutedSky)
        }
        .padding(.vertical, 2)
    }
}


