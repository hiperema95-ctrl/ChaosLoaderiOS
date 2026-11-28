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
            case .hub:
                Sonic06HubScreen()
            case .installedMods:
                InstalledModsScreen()
            case .catalog:
                GameBananaScreen()
            }
        }
        .alert(L10n.savedAlertTitle, isPresented: $store.showSaveConfirmation) {
            Button(L10n.exportToEdgyiOS) {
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

private struct EdgyLogoImage: View {
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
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

private struct EdgyLogoHeaderCard: View {
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            EdgyLogoImage(size: 64, cornerRadius: 14)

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

// MARK: - STEP 1: GAME SELECT (Clean, no pre-selected EdgyiOS top header, no bottom description bar)

struct Sonic06GameSelectScreen: View {
    @EnvironmentObject var store: ModManagerStore

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: L10n.gameSelectHeader)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(L10n.chooseGame)
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .tracking(1.6)
                        .foregroundColor(.white)
                        .padding(.top, 10)

                    Button {
                        store.enterEdgyiOSHub()
                    } label: {
                        HStack(spacing: 14) {
                            Text(">>>")
                                .font(.system(.callout, design: .monospaced).weight(.black))
                                .foregroundColor(SA1Palette.cyanGlow)

                            EdgyLogoImage(size: 54, cornerRadius: 12)

                            VStack(alignment: .leading, spacing: 3) {
                                Text("EDGYIOS")
                                    .font(.system(.headline, design: .rounded).weight(.black))
                                    .tracking(1.4)
                                    .foregroundColor(.white)
                                Text("Shadow The Hedgehog Recompiled · iOS")
                                    .font(.caption.weight(.medium))
                                    .foregroundColor(SA1Palette.mutedSky)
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
                .padding(20)
            }

            Sonic06ChromeFooter()
        }
    }
}

// MARK: - STEP 2: EDGYIOS MENU (Direct Persistent Area, 2 Clean Options, No Disk Banner / No Backup Card)

struct Sonic06HubScreen: View {
    @EnvironmentObject var store: ModManagerStore
    @State private var selectedIndex: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            Sonic06HeaderChrome(title: L10n.edgyMenuHeader)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Button {
                            SA1Feedback.move()
                            store.flowStep = .gameSelect
                        } label: {
                            Label(L10n.gamesBack, systemImage: "chevron.left")
                                .font(.caption.weight(.bold))
                                .foregroundColor(SA1Palette.cyanGlow)
                        }
                        Spacer()
                        Text(L10n.activeModsCounter(enabled: store.mods.filter(\.enabled).count, total: store.mods.count))
                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                            .foregroundColor(SA1Palette.mutedSky)
                    }

                    EdgyLogoHeaderCard(subtitle: "Shadow The Hedgehog Recompiled · iOS")

                    VStack(spacing: 10) {
                        Sonic06MenuRowButton(title: L10n.installedModsMenu, isHighlighted: selectedIndex == 0) {
                            selectedIndex = 0
                            SA1Feedback.confirm()
                            store.flowStep = .installedMods
                        }

                        Sonic06MenuRowButton(title: L10n.modCatalogMenu, isHighlighted: selectedIndex == 1) {
                            selectedIndex = 1
                            SA1Feedback.confirm()
                            store.flowStep = .catalog
                        }
                    }
                }
                .padding(20)
            }

            Sonic06ChromeFooter()
        }
    }
}

// MARK: - Shared Crimson Navigation Strip (Clean: Brand + Audio + Save only — NO MENU / CATALOGO clutter)

private struct Sonic06SubNavBar: View {
    let hasUnsavedChanges: Bool
    let onBrandTap: () -> Void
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

            HStack(spacing: 10) {
                Button(action: onBrandTap) {
                    HStack(spacing: 8) {
                        EdgyLogoImage(size: 28, cornerRadius: 7)
                        Text("EDGYIOS")
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .tracking(1.4)
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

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
                hasUnsavedChanges: store.hasUnsavedChanges,
                onBrandTap: {
                    SA1Feedback.move()
                    store.flowStep = .hub
                },
                onSave: {
                    store.saveChanges()
                }
            )

            if let dl = store.downloadProgress {
                GameBananaDownloadBanner(progress: dl) {
                    store.downloadProgress = nil
                }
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
                    codesSection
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
    @State private var searchText = ""
    @State private var selectedDetail: GBModDetail?

    var body: some View {
        VStack(spacing: 0) {
            Sonic06SubNavBar(
                hasUnsavedChanges: store.hasUnsavedChanges,
                onBrandTap: {
                    SA1Feedback.move()
                    store.flowStep = .hub
                },
                onSave: {
                    store.saveChanges()
                }
            )

            if let dl = store.downloadProgress {
                GameBananaDownloadBanner(progress: dl) {
                    store.downloadProgress = nil
                }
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
        .task {
            if store.catalogMods.isEmpty {
                await store.fetchGameBananaCatalog(page: 1, append: false)
            }
        }
        // Uses GBModDetail's stable `id` (summary.id) directly — never recreates UUID() on download ticks!
        .sheet(item: $selectedDetail) { detail in
            ModDetailSheet(
                detail: detail,
                isDownloadBusy: store.isDownloadingOrExtracting
            ) { file in
                selectedDetail = nil
                Task {
                    await store.downloadAndInstallGameBananaMod(summary: detail.summary, file: file)
                }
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
                    activeDownload: store.downloadProgress,
                    isBusy: store.isDownloadingOrExtracting,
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
        Task {
            let detail = await store.fetchGameBananaDetail(for: mod)
            if let first = detail.files.first(where: { $0.isZip || $0.isSevenZip || $0.isRar }) ?? detail.files.first {
                await store.downloadAndInstallGameBananaMod(summary: mod, file: first)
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

private struct GameBananaDownloadBanner: View {
    let progress: DownloadProgressInfo
    let onDismiss: () -> Void

    private var accentColor: Color {
        if progress.errorMessage != nil { return .red }
        return progress.isFinished ? SA1Palette.emerald : SA1Palette.cyanGlow
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(progress.phase.uppercased())
                        .font(.system(.caption2, design: .rounded).weight(.black))
                        .foregroundColor(accentColor)
                    Text(progress.modName)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(progress.percent)%")
                        .font(.system(.title2, design: .rounded).weight(.black))
                        .foregroundColor(SA1Palette.cyanGlow)
                        .monospacedDigit()
                    if !progress.isFinished && progress.errorMessage == nil && progress.bytesPerSecond > 0 {
                        Text(ModIniParser.formatSpeed(progress.bytesPerSecond))
                            .font(.system(.caption2, design: .monospaced).weight(.bold))
                            .foregroundColor(SA1Palette.cyanGlow.opacity(0.95))
                            .monospacedDigit()
                    }
                }
            }

            ProgressView(value: progress.progress)
                .tint(accentColor)

            HStack {
                statusSubtitle
                Spacer()
                if progress.isFinished {
                    Button(L10n.close, action: onDismiss)
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                }
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.85))
        .overlay(Rectangle().fill(SA1Palette.cyanGlow.opacity(0.5)).frame(height: 1), alignment: .bottom)
    }

    @ViewBuilder
    private var statusSubtitle: some View {
        if let err = progress.errorMessage {
            Text(err)
                .font(.caption2)
                .foregroundColor(.red)
        } else if progress.isFinished {
            Text(L10n.readySaveExportBanner)
                .font(.caption2.weight(.semibold))
                .foregroundColor(SA1Palette.emerald)
        } else if progress.totalBytes > 0 {
            let downloaded = ModIniParser.formatBytes(progress.downloadedBytes)
            let total = ModIniParser.formatBytes(progress.totalBytes)
            let speedSuffix = progress.bytesPerSecond > 0 ? " · \(ModIniParser.formatSpeed(progress.bytesPerSecond))" : ""
            Text("\(downloaded) / \(total)\(speedSuffix) · \(progress.filename)")
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(SA1Palette.mutedSky)
                .lineLimit(1)
        } else {
            Text(progress.filename)
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(SA1Palette.mutedSky)
        }
    }
}

private struct GameBananaCatalogRowCard: View {
    let mod: GBModSummary
    let activeDownload: DownloadProgressInfo?
    let isBusy: Bool
    let onDownload: () -> Void
    let onDetails: () -> Void

    private var downloadLabel: String {
        if let dl = activeDownload, dl.modId == mod.id, !dl.isFinished {
            return "\(dl.percent)%"
        }
        return L10n.downloadBtn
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
                .disabled(isBusy)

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
    let isDownloadBusy: Bool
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
                            .disabled(isDownloadBusy)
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
