import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case it
    case en
    case es
    case fr
    case de
    case pt
    case ja
    case zh
    case ko
    case ru

    var id: String { rawValue }

    var nativeDisplayName: String {
        switch self {
        case .it: return "Italiano"
        case .en: return "English"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .pt: return "Português"
        case .ja: return "日本語"
        case .zh: return "中文"
        case .ko: return "한국어"
        case .ru: return "Русский"
        }
    }

    var flagEmoji: String {
        switch self {
        case .it: return "🇮🇹"
        case .en: return "🇬🇧"
        case .es: return "🇪🇸"
        case .fr: return "🇫🇷"
        case .de: return "🇩🇪"
        case .pt: return "🇧🇷"
        case .ja: return "🇯🇵"
        case .zh: return "🇨🇳"
        case .ko: return "🇰🇷"
        case .ru: return "🇷🇺"
        }
    }

    static let overrideDefaultsKey = "chaosloaderios_language_override"

    /// Resolves the app language using any explicit user override first, otherwise automatically from the iPhone's selected Region & Language.
    static var current: AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: overrideDefaultsKey),
           saved != "auto",
           let explicit = AppLanguage(rawValue: saved) {
            return explicit
        }
        return systemDefault
    }

    static var systemDefault: AppLanguage {
        let locale = Locale.autoupdatingCurrent
        let preferredLang = (Locale.preferredLanguages.first ?? locale.language.languageCode?.identifier ?? "en")
            .lowercased()
            .split(separator: "-")
            .first
            .map(String.init) ?? "en"

        if let regionCode = locale.region?.identifier.uppercased() {
            switch regionCode {
            case "IT", "SM", "VA":
                return .it
            case "ES", "MX", "AR", "CO", "CL", "PE", "VE", "EC", "GT", "CU", "BO", "DO", "HN", "PY", "SV", "NI", "CR", "PA", "UY":
                return .es
            case "FR", "MC":
                return .fr
            case "DE", "AT", "LI":
                return .de
            case "BR", "PT", "AO", "MZ":
                return .pt
            case "JP":
                return .ja
            case "CN", "TW", "HK", "MO":
                return .zh
            case "KR":
                return .ko
            case "RU", "BY", "KZ":
                return .ru
            case "CH":
                if preferredLang == "it" { return .it }
                if preferredLang == "fr" { return .fr }
                return .de
            case "BE":
                return preferredLang == "fr" ? .fr : (fromLanguageCode(preferredLang) ?? .en)
            case "CA":
                return preferredLang == "fr" ? .fr : .en
            case "US", "GB", "AU", "NZ", "IE", "ZA", "SG":
                return .en
            default:
                break
            }
        }

        return fromLanguageCode(preferredLang) ?? .en
    }

    private static func fromLanguageCode(_ code: String) -> AppLanguage? {
        switch code {
        case "it": return .it
        case "en": return .en
        case "es": return .es
        case "fr": return .fr
        case "de": return .de
        case "pt": return .pt
        case "ja": return .ja
        case "zh": return .zh
        case "ko": return .ko
        case "ru": return .ru
        default: return nil
        }
    }
}

@MainActor
final class LanguageSettings: ObservableObject {
    static let shared = LanguageSettings()

    /// "auto" for automatic iPhone region/language detection, or an `AppLanguage.rawValue`.
    @Published var selectedCode: String {
        didSet {
            UserDefaults.standard.set(selectedCode, forKey: AppLanguage.overrideDefaultsKey)
            objectWillChange.send()
        }
    }

    var effectiveLanguage: AppLanguage {
        AppLanguage.current
    }

    private init() {
        self.selectedCode = UserDefaults.standard.string(forKey: AppLanguage.overrideDefaultsKey) ?? "auto"
    }

    func select(_ code: String) {
        selectedCode = code
    }
}

enum L10n {
    private static func pick(
        it: String,
        en: String,
        es: String? = nil,
        fr: String? = nil,
        de: String? = nil,
        pt: String? = nil,
        ja: String? = nil,
        zh: String? = nil,
        ko: String? = nil,
        ru: String? = nil
    ) -> String {
        switch AppLanguage.current {
        case .it: return it
        case .en: return en
        case .es: return es ?? en
        case .fr: return fr ?? en
        case .de: return de ?? en
        case .pt: return pt ?? en
        case .ja: return ja ?? en
        case .zh: return zh ?? en
        case .ko: return ko ?? en
        case .ru: return ru ?? en
        }
    }

    // MARK: - Navigation & Headers
    static var gameSelectHeader: String {
        pick(it: "GAME SELECT", en: "GAME SELECT", es: "SELECCIONAR JUEGO", fr: "CHOIX DU JEU", de: "SPIELAUSWAHL", pt: "SELECIONAR JOGO", ja: "ゲーム選択", zh: "选择游戏", ko: "게임 선택", ru: "ВЫБОР ИГРЫ")
    }
    static var chooseGame: String {
        pick(it: "SCEGLI GIOCO", en: "CHOOSE GAME", es: "ELIGE UN JUEGO", fr: "CHOISIR UN JEU", de: "SPIEL WÄHLEN", pt: "ESCOLHER JOGO", ja: "ゲームを選択", zh: "选择游戏", ko: "게임 선택", ru: "ВЫБЕРИТЕ ИГРУ")
    }
    static var edgyMenuHeader: String {
        pick(it: "EDGYIOS MENU", en: "EDGYIOS MENU", es: "MENÚ EDGYIOS", fr: "MENU EDGYIOS", de: "EDGYIOS-MENÜ", pt: "MENU EDGYIOS", ja: "EDGYIOS メニュー")
    }
    static var gamesBack: String {
        pick(it: "Giochi", en: "Games", es: "Juegos", fr: "Jeux", de: "Spiele", pt: "Jogos", ja: "ゲーム")
    }
    static var menuBack: String {
        pick(it: "MENU", en: "MENU", es: "MENÚ", fr: "MENU", de: "MENÜ", pt: "MENU", ja: "メニュー")
    }
    static var installedModsMenu: String {
        pick(it: "MOD INSTALLATE", en: "INSTALLED MODS", es: "MODS INSTALADOS", fr: "MODS INSTALLÉS", de: "INSTALLIERTE MODS", pt: "MODS INSTALADOS", ja: "導入済みMOD")
    }
    static var modCatalogMenu: String {
        pick(it: "CATALOGO MOD", en: "MOD CATALOG", es: "CATÁLOGO DE MODS", fr: "CATALOGUE DE MODS", de: "MOD-KATALOG", pt: "CATÁLOGO DE MODS", ja: "MODカタログ")
    }
    static var catalogShort: String {
        pick(it: "CATALOGO", en: "CATALOG", es: "CATÁLOGO", fr: "CATALOGUE", de: "KATALOG", pt: "CATÁLOGO", ja: "カタログ")
    }
    static func modsShort(_ count: Int) -> String {
        pick(it: "MOD (\(count))", en: "MODS (\(count))", es: "MODS (\(count))", fr: "MODS (\(count))", de: "MODS (\(count))", pt: "MODS (\(count))", ja: "MOD (\(count))")
    }
    static var save: String {
        pick(it: "SALVA", en: "SAVE", es: "GUARDAR", fr: "SAUVER", de: "SPEICHERN", pt: "SALVAR", ja: "保存")
    }
    static var saveDirty: String {
        pick(it: "SALVA*", en: "SAVE*", es: "GUARDAR*", fr: "SAUVER*", de: "SPEICHERN*", pt: "SALVAR*", ja: "保存*")
    }
    static var close: String {
        pick(it: "Chiudi", en: "Close", es: "Cerrar", fr: "Fermer", de: "Schließen", pt: "Fechar", ja: "閉じる")
    }
    static var ok: String { "OK" }
    static var errorTitle: String {
        pick(it: "Errore", en: "Error", es: "Error", fr: "Erreur", de: "Fehler", pt: "Erro", ja: "エラー")
    }
    static var savedAlertTitle: String {
        pick(it: "Modifiche salvate", en: "Changes Saved", es: "Cambios guardados", fr: "Modifications enregistrées", de: "Änderungen gespeichert", pt: "Alterações salvas", ja: "変更を保存しました")
    }
    static func exportToGame(_ game: ManagedGameID) -> String {
        let name = game.title
        return pick(
            it: "Esporta in \(name)",
            en: "Export to \(name)",
            es: "Exportar a \(name)",
            fr: "Exporter vers \(name)",
            de: "Nach \(name) exportieren",
            pt: "Exportar para \(name)",
            ja: "\(name)へ書き出す",
            zh: "导出至 \(name)",
            ko: "\(name)(으)로 내보내기",
            ru: "Экспорт в \(name)"
        )
    }
    static var exportToEdgyiOS: String {
        exportToGame(.edgyios)
    }
    static var exportModsFolderBtn: String {
        pick(it: "Esporta cartella mods/ in EdgyiOS", en: "Export mods/ folder to EdgyiOS", es: "Exportar carpeta mods/ a EdgyiOS", fr: "Exporter le dossier mods/ vers EdgyiOS", de: "Ordner mods/ nach EdgyiOS exportieren", pt: "Exportar pasta mods/ para EdgyiOS", ja: "mods/フォルダをEdgyiOSへ書き出す")
    }
    static var exportModsFolderFullBtn: String {
        pick(it: "Esporta cartella mods/ in EdgyiOS → ShadowRecomp", en: "Export mods/ folder to EdgyiOS → ShadowRecomp", es: "Exportar mods/ a EdgyiOS → ShadowRecomp", fr: "Exporter mods/ vers EdgyiOS → ShadowRecomp", de: "mods/ nach EdgyiOS → ShadowRecomp exportieren", pt: "Exportar mods/ para EdgyiOS → ShadowRecomp", ja: "mods/をEdgyiOS → ShadowRecompへ書き出す")
    }
    static func activeModsCounter(enabled: Int, total: Int) -> String {
        pick(
            it: "\(enabled)/\(total) mod attive",
            en: "\(enabled)/\(total) active mods",
            es: "\(enabled)/\(total) mods activos",
            fr: "\(enabled)/\(total) mods actifs",
            de: "\(enabled)/\(total) aktive Mods",
            pt: "\(enabled)/\(total) mods ativos",
            ja: "\(enabled)/\(total) MOD有効"
        )
    }

    // MARK: - Installed Mods Screen
    static func installedModsTitle(enabled: Int, total: Int) -> String {
        pick(
            it: "Mod Installate (\(enabled)/\(total))",
            en: "Installed Mods (\(enabled)/\(total))",
            es: "Mods Instalados (\(enabled)/\(total))",
            fr: "Mods Installés (\(enabled)/\(total))",
            de: "Installierte Mods (\(enabled)/\(total))",
            pt: "Mods Instalados (\(enabled)/\(total))",
            ja: "導入済みMOD (\(enabled)/\(total))"
        )
    }
    static var installedModsSubtitle: String {
        pick(
            it: "Riordina, attiva o elimina le mod prima di esportare.",
            en: "Reorder, toggle, or delete mods before exporting.",
            es: "Reordena, activa o elimina mods antes de exportar.",
            fr: "Réorganisez, activez ou supprimez vos mods avant d'exporter.",
            de: "Sortiere, aktiviere oder lösche Mods vor dem Exportieren.",
            pt: "Reordene, ative ou exclua mods antes de exportar.",
            ja: "書き出す前にMODの順序変更・有効化・削除ができます。"
        )
    }
    static var importBtn: String {
        pick(it: "Importa", en: "Import", es: "Importar", fr: "Importer", de: "Importieren", pt: "Importar", ja: "インポート")
    }
    static var noModsInstalled: String {
        pick(
            it: "Nessuna mod installata al momento.",
            en: "No mods installed yet.",
            es: "No hay mods instalados por ahora.",
            fr: "Aucun mod installé pour le moment.",
            de: "Noch keine Mods installiert.",
            pt: "Nenhum mod instalado no momento.",
            ja: "インストール済みのMODはありません。"
        )
    }
    static var openCatalogBtn: String {
        pick(it: "Apri Catalogo Mod", en: "Open Mod Catalog", es: "Abrir Catálogo", fr: "Ouvrir le Catalogue", de: "Mod-Katalog öffnen", pt: "Abrir Catálogo", ja: "MODカタログを開く")
    }
    static func codesSectionTitle(_ activeCount: Int) -> String {
        pick(
            it: "Cheat (\(activeCount) attivi)",
            en: "Cheat (\(activeCount) active)",
            es: "Cheat (\(activeCount) activos)",
            fr: "Cheat (\(activeCount) actifs)",
            de: "Cheat (\(activeCount) aktiv)",
            pt: "Cheat (\(activeCount) ativos)",
            ja: "チート (\(activeCount) 有効)",
            zh: "作弊码 (\(activeCount) 已启用)",
            ko: "치트 (\(activeCount) 활성)",
            ru: "Читы (\(activeCount) актив.)"
        )
    }
    static var modIniOk: String { "mod.ini ✓" }
    static var modIniMissing: String {
        pick(it: "mod.ini mancante", en: "mod.ini missing", es: "falta mod.ini", fr: "mod.ini manquant", de: "mod.ini fehlt", pt: "mod.ini ausente", ja: "mod.ini なし")
    }
    static func filesCount(_ count: Int) -> String {
        pick(it: "\(count) file", en: "\(count) files", es: "\(count) archivos", fr: "\(count) fichiers", de: "\(count) Dateien", pt: "\(count) arquivos", ja: "\(count) ファイル")
    }
    static func modIdNativePatch(_ id: String) -> String {
        pick(
            it: "ModID: \(id) (patch nativa attiva)",
            en: "ModID: \(id) (native patch active)",
            es: "ModID: \(id) (parche nativo activo)",
            fr: "ModID: \(id) (patch natif actif)",
            de: "ModID: \(id) (nativer Patch aktiv)",
            pt: "ModID: \(id) (patch nativo ativo)",
            ja: "ModID: \(id) (ネイティブパッチ有効)"
        )
    }
    static var missingAssetsWarning: String {
        pick(
            it: "Avviso: cartella senza game/ o replace.ini — riscarica la mod dal Catalogo per estrarre l'archivio.",
            en: "Warning: folder has no game/ or replace.ini — re-download from Catalog to extract the archive.",
            es: "Aviso: carpeta sin game/ o replace.ini — vuelve a descargar el mod desde el Catálogo.",
            fr: "Attention : dossier sans game/ ni replace.ini — retéléchargez le mod depuis le Catalogue.",
            de: "Hinweis: Kein game/ oder replace.ini gefunden — Mod erneut aus dem Katalog laden.",
            pt: "Aviso: pasta sem game/ ou replace.ini — baixe novamente no Catálogo.",
            ja: "警告: game/ または replace.ini がありません。カタログから再ダウンロードしてください。"
        )
    }
    static var moveUp: String {
        pick(it: "Su", en: "Up", es: "Subir", fr: "Haut", de: "Hoch", pt: "Subir", ja: "上へ")
    }
    static var moveDown: String {
        pick(it: "Giù", en: "Down", es: "Bajar", fr: "Bas", de: "Runter", pt: "Descer", ja: "下へ")
    }
    static var remove: String {
        pick(it: "Rimuovi", en: "Remove", es: "Eliminar", fr: "Supprimer", de: "Entfernen", pt: "Remover", ja: "削除")
    }
    static var configureBtn: String {
        pick(it: "Configura", en: "Configure", es: "Configurar", fr: "Configurer", de: "Konfigurieren", pt: "Configurar", ja: "設定")
    }
    static var configureModTitle: String {
        pick(it: "Configura Mod", en: "Configure Mod", es: "Configurar Mod", fr: "Configurer le Mod", de: "Mod konfigurieren", pt: "Configurar Mod", ja: "MOD設定")
    }
    static var applyConfigBtn: String {
        pick(it: "Applica", en: "Apply", es: "Aplicar", fr: "Appliquer", de: "Übernehmen", pt: "Aplicar", ja: "適用")
    }
    static var resetDefaultsBtn: String {
        pick(it: "Ripristina", en: "Reset", es: "Restablecer", fr: "Réinitialiser", de: "Zurücksetzen", pt: "Redefinir", ja: "リセット")
    }
    static var unsavedChangesPending: String {
        pick(
            it: "Modifiche non salvate: premi SALVA per confermare ed esportare.",
            en: "Unsaved changes: tap SAVE to apply and export.",
            es: "Cambios sin guardar: pulsa GUARDAR para confirmar y exportar.",
            fr: "Modifications non enregistrées : appuyez sur SAUVER pour confirmer.",
            de: "Ungespeicherte Änderungen: Tippe auf SPEICHERN zum Übernehmen.",
            pt: "Alterações não salvas: toque em SALVAR para confirmar e exportar.",
            ja: "未保存の変更があります：「保存」を押して確定してください。"
        )
    }
    static var undoChangesBtn: String {
        pick(it: "Annulla", en: "Undo", es: "Deshacer", fr: "Annuler", de: "Rückgängig", pt: "Desfazer", ja: "元に戻す")
    }

    // MARK: - GameBanana Catalog & Mod Details
    static var catalogTitle: String {
        pick(
            it: "Catalogo Mod GameBanana",
            en: "GameBanana Mod Catalog",
            es: "Catálogo de Mods GameBanana",
            fr: "Catalogue de Mods GameBanana",
            de: "GameBanana Mod-Katalog",
            pt: "Catálogo de Mods GameBanana",
            ja: "GameBanana MODカタログ"
        )
    }
    static var classicHub: String {
        pick(it: "Hub Classico (6218)", en: "Classic Hub (6218)", es: "Hub Clásico (6218)", fr: "Hub Classique (6218)", de: "Klassik-Hub (6218)", pt: "Hub Clássico (6218)", ja: "クラシック (6218)")
    }
    static var sortMostDownloaded: String {
        pick(it: "Più scaricate", en: "Most Downloaded", es: "Más descargados", fr: "Plus téléchargés", de: "Meistgeladen", pt: "Mais baixados", ja: "人気順")
    }
    static var sortMostLiked: String {
        pick(it: "Più apprezzate", en: "Most Liked", es: "Más gustados", fr: "Plus aimés", de: "Beliebteste", pt: "Mais curtidos", ja: "高評価")
    }
    static var sortNewest: String {
        pick(it: "Più recenti", en: "Newest", es: "Más recientes", fr: "Plus récents", de: "Neueste", pt: "Mais recentes", ja: "新着順")
    }
    static var searchPlaceholder: String {
        pick(
            it: "Cerca nome, ID (741459) o link...",
            en: "Search name, ID (741459) or link...",
            es: "Buscar nombre, ID (741459) o enlace...",
            fr: "Nom, ID (741459) ou lien...",
            de: "Name, ID (741459) oder Link...",
            pt: "Buscar nome, ID (741459) ou link...",
            ja: "名前、ID (741459)、URLで検索..."
        )
    }
    static var searchBtn: String {
        pick(it: "Cerca", en: "Search", es: "Buscar", fr: "Chercher", de: "Suchen", pt: "Buscar", ja: "検索")
    }
    static func catalogCountSummary(shown: Int, total: Int) -> String {
        pick(
            it: "Mostrate \(shown) di \(total) mod · Supporto nativo .zip, .7z e .rar",
            en: "Showing \(shown) of \(total) mods · Native .zip, .7z & .rar support",
            es: "Mostrando \(shown) de \(total) mods · Soporte nativo .zip, .7z y .rar",
            fr: "\(shown) sur \(total) mods · Support natif .zip, .7z et .rar",
            de: "\(shown) von \(total) Mods · Nativer .zip-, .7z- & .rar-Support",
            pt: "Mostrando \(shown) de \(total) mods · Suporte nativo .zip, .7z e .rar",
            ja: "\(total)件中 \(shown)件を表示 · .zip / .7z / .rar ネイティブ対応"
        )
    }
    static var loadingCatalog: String {
        pick(
            it: "Caricamento catalogo GameBanana...",
            en: "Loading GameBanana catalog...",
            es: "Cargando catálogo de GameBanana...",
            fr: "Chargement du catalogue GameBanana...",
            de: "GameBanana-Katalog wird geladen...",
            pt: "Carregando catálogo GameBanana...",
            ja: "GameBananaカタログを読み込み中..."
        )
    }
    static var loadMoreMods: String {
        pick(it: "Carica Altre Mod", en: "Load More Mods", es: "Cargar Más Mods", fr: "Charger Plus de Mods", de: "Mehr Mods laden", pt: "Carregar Mais Mods", ja: "さらにMODを読み込む")
    }
    static var downloadBtn: String {
        pick(it: "Scarica", en: "Download", es: "Descargar", fr: "Télécharger", de: "Laden", pt: "Baixar", ja: "ダウンロード")
    }
    static var detailsBtn: String {
        pick(it: "Dettagli", en: "Details", es: "Detalles", fr: "Détails", de: "Details", pt: "Detalhes", ja: "詳細")
    }
    static var modDetailsTitle: String {
        pick(it: "Dettagli Mod", en: "Mod Details", es: "Detalles del Mod", fr: "Détails du Mod", de: "Mod-Details", pt: "Detalhes do Mod", ja: "MOD詳細")
    }
    static var previewUnavailable: String {
        pick(it: "Anteprima non disponibile", en: "Preview unavailable", es: "Vista previa no disponible", fr: "Aperçu indisponible", de: "Vorschau nicht verfügbar", pt: "Prévia indisponível", ja: "プレビューを表示できません")
    }
    static var downloadableFilesHeader: String {
        pick(
            it: "File scaricabili (.zip, .7z e .rar estratti automaticamente)",
            en: "Downloadable files (.zip, .7z & .rar extracted automatically)",
            es: "Archivos descargables (.zip, .7z y .rar extraídos automáticamente)",
            fr: "Fichiers téléchargeables (.zip, .7z et .rar extraits automatiquement)",
            de: "Download-Dateien (.zip, .7z & .rar automatisch entpackt)",
            pt: "Arquivos para download (.zip, .7z e .rar extraídos automaticamente)",
            ja: "ダウンロード可能ファイル (.zip / .7z / .rar 自動展開)"
        )
    }
    static var sevenZipNote: String {
        pick(
            it: "Archivio .7z: estratto nativamente preservando mod.ini, ModID e cartella game/.",
            en: ".7z archive: extracted natively preserving mod.ini, ModID and game/ folder.",
            es: "Archivo .7z: extraído nativamente conservando mod.ini, ModID y game/.",
            fr: "Archive .7z : extraite nativement avec mod.ini, ModID et le dossier game/.",
            de: ".7z-Archiv: nativ entpackt inkl. mod.ini, ModID und game/-Ordner.",
            pt: "Arquivo .7z: extraído nativamente preservando mod.ini, ModID e pasta game/.",
            ja: ".7zアーカイブ: mod.ini・ModID・game/フォルダを保持してネイティブ展開します。"
        )
    }
    static var rarNote: String {
        pick(
            it: "Archivio .rar: estratto nativamente (RAR/RAR5) preservando mod.ini e cartella game/.",
            en: ".rar archive: extracted natively (RAR/RAR5) preserving mod.ini and game/ folder.",
            es: "Archivo .rar: extraído nativamente (RAR/RAR5) conservando mod.ini y game/.",
            fr: "Archive .rar : extraite nativement (RAR/RAR5) avec mod.ini et game/.",
            de: ".rar-Archiv: nativ entpackt (RAR/RAR5) inkl. mod.ini und game/-Ordner.",
            pt: "Arquivo .rar: extraído nativamente (RAR/RAR5) preservando mod.ini e pasta game/.",
            ja: ".rarアーカイブ: RAR/RAR5をネイティブ展開しmod.iniとgame/を保持します。"
        )
    }
    static var downloadAndInstallBtn: String {
        pick(it: "Scarica e Installa", en: "Download & Install", es: "Descargar e Instalar", fr: "Télécharger & Installer", de: "Herunterladen & Installieren", pt: "Baixar e Instalar", ja: "ダウンロード＆導入")
    }
    static func readySaveExportBanner(for game: ManagedGameID) -> String {
        let name = game.title
        return pick(
            it: "Pronta! Premi SALVA ed esporta in \(name).",
            en: "Ready! Tap SAVE and export to \(name).",
            es: "¡Listo! Pulsa GUARDAR y exporta a \(name).",
            fr: "Prêt ! Touchez SAUVER puis exportez vers \(name).",
            de: "Fertig! Tippe auf SPEICHERN und exportiere nach \(name).",
            pt: "Pronto! Toque em SALVAR e exporte para \(name).",
            ja: "完了！保存を押して\(name)へ書き出してください。",
            zh: "就绪！点击保存并导出到 \(name)。",
            ko: "준비 완료! 저장을 눌러 \(name)(으)로 내보내세요.",
            ru: "Готово! Нажмите СОХРАНИТЬ и экспортируйте в \(name)."
        )
    }
    static var readySaveExportBanner: String {
        readySaveExportBanner(for: .edgyios)
    }

    // MARK: - Download Phases & Store Messages
    static var phaseDownloading: String {
        pick(it: "Scaricamento", en: "Downloading", es: "Descargando", fr: "Téléchargement", de: "Wird geladen", pt: "Baixando", ja: "ダウンロード中")
    }
    static var phaseExtractingZip: String {
        pick(it: "Estrazione ZIP", en: "Extracting ZIP", es: "Extrayendo ZIP", fr: "Extraction ZIP", de: "ZIP entpacken", pt: "Extraindo ZIP", ja: "ZIP展開中")
    }
    static var phaseExtracting7z: String {
        pick(it: "Estrazione .7z", en: "Extracting .7z", es: "Extrayendo .7z", fr: "Extraction .7z", de: ".7z entpacken", pt: "Extraindo .7z", ja: ".7z展開中")
    }
    static var phaseExtractingRar: String {
        pick(it: "Estrazione .rar", en: "Extracting .rar", es: "Extrayendo .rar", fr: "Extraction .rar", de: ".rar entpacken", pt: "Extraindo .rar", ja: ".rar展開中")
    }
    static func phaseCompleted(_ fileCount: Int) -> String {
        pick(
            it: "Completato (\(fileCount) file)",
            en: "Completed (\(fileCount) files)",
            es: "Completado (\(fileCount) archivos)",
            fr: "Terminé (\(fileCount) fichiers)",
            de: "Abgeschlossen (\(fileCount) Dateien)",
            pt: "Concluído (\(fileCount) arquivos)",
            ja: "完了 (\(fileCount) ファイル)"
        )
    }
    static func saveSummary(mods: Int, codes: Int, game: ManagedGameID = .edgyios) -> String {
        let name = game.title
        let path = game.exportFolderPath
        return pick(
            it: "Pacchetto mods/ pronto (\(mods) mod attive, \(codes) codici).\n\nTocca \"Esporta in \(name)\" e salva dentro:\nSu iPhone → \(path)\n(se chiede di sostituire \"mods\", accetta).",
            en: "mods/ package ready (\(mods) active mods, \(codes) codes).\n\nTap \"Export to \(name)\" and save inside:\nOn My iPhone → \(path)\n(accept if asked to replace \"mods\").",
            es: "Paquete mods/ listo (\(mods) mods activos, \(codes) códigos).\n\nToca \"Exportar a \(name)\" y guarda en:\nEn mi iPhone → \(path)\n(acepta si pide reemplazar \"mods\").",
            fr: "Paquet mods/ prêt (\(mods) mods actifs, \(codes) codes).\n\nTouchez « Exporter vers \(name) » et enregistrez dans :\nSur mon iPhone → \(path)\n(acceptez de remplacer « mods »).",
            de: "mods/-Paket bereit (\(mods) aktive Mods, \(codes) Codes).\n\nTippe auf „Nach \(name) exportieren“ und speichere in:\nAuf meinem iPhone → \(path)\n(Ersetzen von „mods“ bestätigen).",
            pt: "Pacote mods/ pronto (\(mods) mods ativos, \(codes) códigos).\n\nToque em \"Exportar para \(name)\" e salve em:\nNo Meu iPhone → \(path)\n(aceite se pedir para substituir \"mods\").",
            ja: "mods/パッケージ準備完了（MOD \(mods)件・コード \(codes)件）。\n\n「\(name)へ書き出す」をタップして保存先を選択:\nこのiPhone内 → \(path)\n（「mods」の置き換えを求められたら許可）。",
            zh: "mods/ 包已就绪（\(mods) 个已启用 Mod，\(codes) 个作弊码）。\n\n点击“导出至 \(name)”并保存到：\n我的 iPhone → \(path)\n（如提示替换“mods”，请确认）。",
            ko: "mods/ 패키지 준비 완료 (활성 모드 \(mods)개, 코드 \(codes)개).\n\n\"\(name)(으)로 내보내기\"를 눌러 다음 위치에 저장하세요:\n나의 iPhone → \(path)\n(\"mods\" 덮어쓰기 안내가 나오면 허용).",
            ru: "Пакет mods/ готов (активных модов: \(mods), кодов: \(codes)).\n\nНажмите «Экспорт в \(name)» и сохраните в:\nНа iPhone → \(path)\n(подтвердите замену «mods» при запросе)."
        )
    }
    static func modReadyDefaultDesc(for game: ManagedGameID) -> String {
        let name = game.title
        return pick(
            it: "Mod pronta per \(name).",
            en: "Mod ready for \(name).",
            es: "Mod listo para \(name).",
            fr: "Mod prêt pour \(name).",
            de: "Mod bereit für \(name).",
            pt: "Mod pronto para \(name).",
            ja: "\(name)用MOD。",
            zh: "适用于 \(name) 的 Mod。",
            ko: "\(name)용 모드.",
            ru: "Мод готов для \(name)."
        )
    }
    static var modReadyDefaultDesc: String {
        modReadyDefaultDesc(for: .edgyios)
    }
    static var detailsUnavailable: String {
        pick(it: "Dettagli non disponibili.", en: "Details unavailable.", es: "Detalles no disponibles.", fr: "Détails indisponibles.", de: "Details nicht verfügbar.", pt: "Detalhes indisponíveis.", ja: "詳細を取得できませんでした。")
    }
    static var gameBananaFetchError: String {
        pick(it: "Impossibile recuperare i file da GameBanana.", en: "Could not fetch files from GameBanana.", es: "No se pudieron obtener los archivos de GameBanana.", fr: "Impossible de récupérer les fichiers depuis GameBanana.", de: "Dateien konnten nicht von GameBanana geladen werden.", pt: "Não foi possível obter os arquivos do GameBanana.", ja: "GameBananaからファイルを取得できませんでした。")
    }
    static var installFailedPrefix: String {
        pick(it: "Installazione fallita:", en: "Installation failed:", es: "Error de instalación:", fr: "Échec de l'installation :", de: "Installation fehlgeschlagen:", pt: "Falha na instalação:", ja: "インストール失敗:")
    }
    static var saveErrorPrefix: String {
        pick(it: "Errore salvataggio:", en: "Save error:", es: "Error al guardar:", fr: "Erreur d'enregistrement :", de: "Speicherfehler:", pt: "Erro ao salvar:", ja: "保存エラー:")
    }
    static var noModsFolderToExport: String {
        pick(it: "Nessuna cartella mods/ trovata da esportare.", en: "No mods/ folder found to export.", es: "No se encontró ninguna carpeta mods/ para exportar.", fr: "Aucun dossier mods/ trouvé à exporter.", de: "Kein Ordner mods/ zum Exportieren gefunden.", pt: "Nenhuma pasta mods/ encontrada para exportar.", ja: "書き出すmods/フォルダが見つかりません。")
    }

    // MARK: - Archive Extraction Errors
    static var errInvalidArchive: String {
        pick(it: "Archivio ZIP non valido o danneggiato.", en: "Invalid or corrupted ZIP archive.", es: "Archivo ZIP inválido o dañado.", fr: "Archive ZIP invalide ou corrompue.", de: "Ungültiges oder beschädigtes ZIP-Archiv.", pt: "Arquivo ZIP inválido ou corrompido.", ja: "無効または破損したZIPアーカイブです。")
    }
    static func errUnsupportedCompression(_ method: UInt16) -> String {
        pick(it: "Metodo di compressione ZIP non supportato (\(method)).", en: "Unsupported ZIP compression method (\(method)).")
    }
    static func errUnsupportedFormat(_ ext: String) -> String {
        pick(
            it: "Formato archivio .\(ext) non supportato (supportati .zip, .7z e .rar).",
            en: "Archive format .\(ext) is not supported (.zip, .7z & .rar supported).",
            es: "Formato .\(ext) no compatible (se admiten .zip, .7z y .rar).",
            fr: "Format d'archive .\(ext) non pris en charge (.zip, .7z et .rar supportés).",
            de: "Archivformat .\(ext) wird nicht unterstützt (.zip, .7z & .rar unterstützt).",
            pt: "Formato .\(ext) não suportado (.zip, .7z e .rar suportados).",
            ja: "アーカイブ形式 .\(ext) は未対応です（.zip / .7z / .rar 対応）。"
        )
    }
    static var errInflateFailed: String {
        pick(it: "Impossibile decomprimere un file dell'archivio ZIP.", en: "Failed to decompress a file in the ZIP archive.")
    }
    static var errUnsafePath: String {
        pick(it: "Percorso file non sicuro rilevato nell'archivio.", en: "Unsafe file path detected in archive.")
    }
    static var errSevenZipUnavailable: String {
        pick(it: "Libreria PLzmaSDK non collegata per archivi .7z.", en: "PLzmaSDK library not linked for .7z archives.")
    }
    static func errSevenZipFailed(_ reason: String) -> String {
        pick(it: "Errore estrazione .7z: \(reason)", en: ".7z extraction failed: \(reason)")
    }
    static var errRarUnavailable: String {
        pick(it: "Libreria Unrar non collegata per archivi .rar.", en: "Unrar library not linked for .rar archives.")
    }
    static func errRarFailed(_ reason: String) -> String {
        pick(it: "Errore estrazione .rar: \(reason)", en: ".rar extraction failed: \(reason)")
    }
    static var errEmptyArchive: String {
        pick(it: "L'archivio estratto non contiene alcun file.", en: "The extracted archive contains no files.")
    }
    static func errCoordinationFailed(_ reason: String) -> String {
        pick(it: "Accesso coordinato iOS fallito: \(reason)", en: "iOS coordinated file access failed: \(reason)")
    }
    static func errWriteVerificationFailed(_ path: String) -> String {
        pick(it: "Verifica scrittura fallita: i file non risultano presenti in \(path).", en: "Write verification failed: files were not found in \(path).")
    }
    static var phaseResolvingOneClick: String {
        pick(
            it: "Connessione a GameBanana 1-Click...",
            en: "Connecting to GameBanana 1-Click...",
            es: "Conectando con GameBanana 1-Click...",
            fr: "Connexion à GameBanana 1-Click...",
            de: "Verbindung zu GameBanana 1-Click...",
            pt: "Conectando ao GameBanana 1-Click...",
            ja: "GameBanana 1-Click に接続中..."
        )
    }
    static var oneClickInvalidLink: String {
        pick(
            it: "Link 1-Click GameBanana non valido o non supportato.",
            en: "Invalid or unsupported GameBanana 1-Click link.",
            es: "Enlace 1-Click de GameBanana no válido.",
            fr: "Lien 1-Click GameBanana invalide.",
            de: "Ungültiger GameBanana 1-Click-Link.",
            pt: "Link 1-Click do GameBanana inválido.",
            ja: "無効な GameBanana 1-Click リンクです。"
        )
    }
    static var oneClickBusyDownload: String {
        pick(
            it: "Un download è già in corso. Attendi il completamento prima di avviarne un altro.",
            en: "A download is already in progress. Wait for it to finish before starting another.",
            es: "Ya hay una descarga en curso. Espera a que termine.",
            fr: "Un téléchargement est déjà en cours. Patientez jusqu'à la fin.",
            de: "Ein Download läuft bereits. Bitte warte bis zum Abschluss.",
            pt: "Já existe um download em andamento. Aguarde a conclusão.",
            ja: "すでにダウンロードが進行中です。完了までお待ちください。",
            zh: "已有下载正在进行，请等待完成。",
            ko: "이미 다운로드가 진행 중입니다. 완료될 때까지 기다려 주세요.",
            ru: "Загрузка уже выполняется. Дождитесь её завершения."
        )
    }
    static var cancelDownloadBtn: String {
        pick(
            it: "Annulla",
            en: "Cancel",
            es: "Cancelar",
            fr: "Annuler",
            de: "Abbrechen",
            pt: "Cancelar",
            ja: "キャンセル",
            zh: "取消",
            ko: "취소",
            ru: "Отмена"
        )
    }
    static var phaseQueued: String {
        pick(
            it: "In coda",
            en: "Queued",
            es: "En cola",
            fr: "En file",
            de: "Warteschlange",
            pt: "Na fila",
            ja: "待機中",
            zh: "排队中",
            ko: "대기 중",
            ru: "В очереди"
        )
    }
    static var phasePaused: String {
        pick(
            it: "In pausa",
            en: "Paused",
            es: "En pausa",
            fr: "En pause",
            de: "Pausiert",
            pt: "Pausado",
            ja: "一時停止",
            zh: "已暂停",
            ko: "일시정지",
            ru: "На паузе"
        )
    }
    static var pauseBtn: String {
        pick(
            it: "Pausa",
            en: "Pause",
            es: "Pausar",
            fr: "Pause",
            de: "Pause",
            pt: "Pausar",
            ja: "一時停止",
            zh: "暂停",
            ko: "일시정지",
            ru: "Пауза"
        )
    }
    static var resumeBtn: String {
        pick(
            it: "Riprendi",
            en: "Resume",
            es: "Reanudar",
            fr: "Reprendre",
            de: "Fortsetzen",
            pt: "Retomar",
            ja: "再開",
            zh: "继续",
            ko: "재개",
            ru: "Продолжить"
        )
    }
    static var startNowBtn: String {
        pick(
            it: "Avvia",
            en: "Start",
            es: "Iniciar",
            fr: "Lancer",
            de: "Starten",
            pt: "Iniciar",
            ja: "開始",
            zh: "立即开始",
            ko: "시작",
            ru: "Запустить"
        )
    }
    static func downloadQueueHeader(_ count: Int) -> String {
        pick(
            it: "Coda download (\(count))",
            en: "Download Queue (\(count))",
            es: "Cola de descargas (\(count))",
            fr: "File de téléchargement (\(count))",
            de: "Download-Warteschlange (\(count))",
            pt: "Fila de downloads (\(count))",
            ja: "ダウンロードキュー (\(count))",
            zh: "下载队列 (\(count))",
            ko: "다운로드 대기열 (\(count))",
            ru: "Очередь загрузок (\(count))"
        )
    }
    static var clearFinishedBtn: String {
        pick(
            it: "Pulisci",
            en: "Clear",
            es: "Limpiar",
            fr: "Effacer",
            de: "Leeren",
            pt: "Limpar",
            ja: "クリア",
            zh: "清除",
            ko: "정리",
            ru: "Очистить"
        )
    }
    static var averageProgressLabel: String {
        pick(
            it: "Media",
            en: "Avg",
            es: "Media",
            fr: "Moy.",
            de: "Ø",
            pt: "Média",
            ja: "平均",
            zh: "平均",
            ko: "평균",
            ru: "Средн."
        )
    }
    static var languageTitle: String {
        pick(
            it: "Lingua",
            en: "Language",
            es: "Idioma",
            fr: "Langue",
            de: "Sprache",
            pt: "Idioma",
            ja: "言語",
            zh: "语言",
            ko: "언어",
            ru: "Язык"
        )
    }
    static var languageAuto: String {
        pick(
            it: "Automatica (Dispositivo)",
            en: "Automatic (Device)",
            es: "Automático (Dispositivo)",
            fr: "Automatique (Appareil)",
            de: "Automatisch (Gerät)",
            pt: "Automático (Dispositivo)",
            ja: "自動（デバイス設定）",
            zh: "自动（跟随系统）",
            ko: "자동 (기기 설정)",
            ru: "Авто (Устройство)"
        )
    }
    static var creditsBtn: String {
        pick(
            it: "Crediti del Progetto",
            en: "Project Credits",
            es: "Créditos del Proyecto",
            fr: "Crédits du Projet",
            de: "Projekt-Credits",
            pt: "Créditos do Projeto",
            ja: "プロジェクトクレジット",
            zh: "项目致谢",
            ko: "프로젝트 크레딧",
            ru: "О проекте и авторах"
        )
    }
    static var creditsTitle: String {
        pick(
            it: "Crediti",
            en: "Credits",
            es: "Créditos",
            fr: "Crédits",
            de: "Credits",
            pt: "Créditos",
            ja: "クレジット",
            zh: "致谢",
            ko: "크레딧",
            ru: "Авторы"
        )
    }
    static var creditsHowBuiltTitle: String {
        pick(
            it: "Come è stato sviluppato",
            en: "How It Was Built",
            es: "Cómo se desarrolló",
            fr: "Développement",
            de: "Entwicklung",
            pt: "Como foi desenvolvido",
            ja: "開発構成",
            zh: "开发方式",
            ko: "개발 방식",
            ru: "Как создавалось"
        )
    }
    static var creditsHowBuiltBody: String {
        pick(
            it: "ChaosLoaderiOS è un'app iOS nativa scritta in SwiftUI e Swift 5.9, generata con XcodeGen e compilata tramite GitHub Actions per l'installazione con Feather e LiveContainer. Gestisce mod e cheat per EdgyiOS (ShadowRecomp) e KronosiOS (MarathonRecomp) con download in background (URLSession), Dynamic Island (ActivityKit/WidgetKit), 1-Click GameBanana (shthrmm:, sonic06mm:, hedgemm:) ed editor nativo configschema.xml.",
            en: "ChaosLoaderiOS is a native iOS app written in SwiftUI & Swift 5.9, generated with XcodeGen and built via GitHub Actions for Feather and LiveContainer. It manages mods and cheats for EdgyiOS (ShadowRecomp) and KronosiOS (MarathonRecomp) with background URLSession downloads, Dynamic Island Live Activities (ActivityKit/WidgetKit), GameBanana 1-Click (shthrmm:, sonic06mm:, hedgemm:), and native configschema.xml editing.",
            es: "ChaosLoaderiOS es una app nativa de iOS en SwiftUI y Swift 5.9, compilada con XcodeGen y GitHub Actions para Feather y LiveContainer. Gestiona mods y trucos para EdgyiOS (ShadowRecomp) y KronosiOS (MarathonRecomp) con descargas en segundo plano, Dynamic Island, 1-Click de GameBanana (shthrmm:, sonic06mm:, hedgemm:) y editor configschema.xml.",
            fr: "ChaosLoaderiOS est une app iOS native en SwiftUI et Swift 5.9, générée avec XcodeGen et compilée via GitHub Actions pour Feather et LiveContainer. Elle gère les mods et codes pour EdgyiOS (ShadowRecomp) et KronosiOS (MarathonRecomp) avec téléchargements en arrière-plan, Dynamic Island, 1-Click GameBanana (shthrmm:, sonic06mm:, hedgemm:) et éditeur configschema.xml.",
            de: "ChaosLoaderiOS ist eine native iOS-App in SwiftUI & Swift 5.9, erstellt mit XcodeGen und GitHub Actions für Feather und LiveContainer. Sie verwaltet Mods & Cheats für EdgyiOS (ShadowRecomp) und KronosiOS (MarathonRecomp) mit Hintergrund-Downloads, Dynamic Island, GameBanana 1-Click (shthrmm:, sonic06mm:, hedgemm:) und configschema.xml.",
            pt: "ChaosLoaderiOS é um app iOS nativo em SwiftUI e Swift 5.9, compilado com XcodeGen e GitHub Actions para Feather e LiveContainer. Gerencia mods e cheats para EdgyiOS (ShadowRecomp) e KronosiOS (MarathonRecomp) com downloads em segundo plano, Dynamic Island, 1-Click GameBanana (shthrmm:, sonic06mm:, hedgemm:) e editor configschema.xml.",
            ja: "ChaosLoaderiOS は SwiftUI と Swift 5.9 で開発されたネイティブ iOS アプリです。EdgyiOS (ShadowRecomp) と KronosiOS (MarathonRecomp) のMOD・チート管理、バックグラウンドダウンロード、Dynamic Island、GameBanana 1-Click (shthrmm: / sonic06mm: / hedgemm:)、configschema.xml 設定に対応しています。",
            zh: "ChaosLoaderiOS 是使用 SwiftUI 与 Swift 5.9 开发的原生 iOS 应用，支持管理 EdgyiOS (ShadowRecomp) 与 KronosiOS (MarathonRecomp) 的 Mod 与作弊码，并集成后台下载、灵动岛实时活动、GameBanana 一键安装 (shthrmm:、sonic06mm:、hedgemm:) 与原生 configschema.xml 配置。",
            ko: "ChaosLoaderiOS는 SwiftUI와 Swift 5.9로 제작된 네이티브 iOS 앱으로, EdgyiOS(ShadowRecomp)와 KronosiOS(MarathonRecomp)의 모드 및 치트 관리, 백그라운드 다운로드, Dynamic Island, GameBanana 1-Click(shthrmm:, sonic06mm:, hedgemm:), configschema.xml 설정을 지원합니다.",
            ru: "ChaosLoaderiOS — нативное iOS-приложение на SwiftUI и Swift 5.9 для управления модами и читами EdgyiOS (ShadowRecomp) и KronosiOS (MarathonRecomp) с фоновой загрузкой, Dynamic Island, ссылками 1-Click GameBanana (shthrmm:, sonic06mm:, hedgemm:) и редактором configschema.xml."
        )
    }
    static var creditsReposTitle: String {
        pick(
            it: "Repository e Progetti di Riferimento",
            en: "Repositories & Reference Projects",
            es: "Repositorios y Proyectos de Referencia",
            fr: "Dépôts et Projets de Référence",
            de: "Repositories & Referenzprojekte",
            pt: "Repositórios e Projetos de Referência",
            ja: "リポジトリ・参照プロジェクト",
            zh: "参考仓库与项目",
            ko: "저장소 및 참조 프로젝트",
            ru: "Репозитории и базовые проекты"
        )
    }
    static var creditsRepoEdgyiOS: String {
        pick(
            it: "Port nativo iOS di Shadow The Hedgehog creato da hiperema (app companion di ChaosLoaderiOS)",
            en: "Native iOS port of Shadow The Hedgehog created by hiperema (ChaosLoaderiOS companion app)",
            es: "Port nativo de iOS de Shadow The Hedgehog creado por hiperema (app compañera de ChaosLoaderiOS)",
            fr: "Portage iOS natif de Shadow The Hedgehog créé par hiperema (application compagnon de ChaosLoaderiOS)",
            de: "Nativer iOS-Port von Shadow The Hedgehog von hiperema (Begleit-App für ChaosLoaderiOS)",
            pt: "Port nativo de iOS de Shadow The Hedgehog criado por hiperema (app companheiro do ChaosLoaderiOS)",
            ja: "hiperema 制作の Shadow The Hedgehog ネイティブ iOS ポート（ChaosLoaderiOS 連携アプリ）",
            zh: "由 hiperema 打造的 Shadow The Hedgehog 原生 iOS 移植版（ChaosLoaderiOS 配套应用）",
            ko: "hiperema가 제작한 Shadow The Hedgehog 네이티브 iOS 포트 (ChaosLoaderiOS 연동 앱)",
            ru: "Нативный iOS-порт Shadow The Hedgehog от hiperema (основное приложение для ChaosLoaderiOS)"
        )
    }
    static var creditsRepoKronosiOS: String {
        pick(
            it: "Port nativo iOS di Sonic '06 (MarathonRecomp) creato da hiperema con bridge mod ChaosLoaderiOS",
            en: "Native iOS port of Sonic '06 (MarathonRecomp) created by hiperema with ChaosLoaderiOS mod bridge",
            es: "Port nativo de iOS de Sonic '06 (MarathonRecomp) creado por hiperema con soporte ChaosLoaderiOS",
            fr: "Portage iOS natif de Sonic '06 (MarathonRecomp) créé par hiperema avec pont ChaosLoaderiOS",
            de: "Nativer iOS-Port von Sonic '06 (MarathonRecomp) von hiperema mit ChaosLoaderiOS-Bridge",
            pt: "Port nativo de iOS de Sonic '06 (MarathonRecomp) criado por hiperema com suporte ChaosLoaderiOS",
            ja: "hiperema 制作の Sonic '06 (MarathonRecomp) ネイティブ iOS ポート（ChaosLoaderiOS 連携対応）",
            zh: "由 hiperema 打造的 Sonic '06 (MarathonRecomp) 原生 iOS 移植版（支持 ChaosLoaderiOS）",
            ko: "hiperema가 제작한 Sonic '06 (MarathonRecomp) 네이티브 iOS 포트 (ChaosLoaderiOS 연동)",
            ru: "Нативный iOS-порт Sonic '06 (MarathonRecomp) от hiperema с поддержкой ChaosLoaderiOS"
        )
    }
    static var creditsRepoShadowRecomp: String {
        pick(
            it: "Motore EdgyiOS e formato profili ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)",
            en: "EdgyiOS engine & ShadowRecomp profile format (profiles.json, Default.json, ModsConfig.toml)",
            es: "Motor EdgyiOS y formato de perfiles ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)",
            fr: "Moteur EdgyiOS et format de profils ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)",
            de: "EdgyiOS-Engine & ShadowRecomp-Profilformat (profiles.json, Default.json, ModsConfig.toml)",
            pt: "Motor EdgyiOS e formato de perfis ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)",
            ja: "EdgyiOS エンジンおよび ShadowRecomp プロファイル形式 (profiles.json / Default.json / ModsConfig.toml)",
            zh: "EdgyiOS 引擎与 ShadowRecomp 配置文件格式 (profiles.json、Default.json、ModsConfig.toml)",
            ko: "EdgyiOS 엔진 및 ShadowRecomp 프로필 형식 (profiles.json, Default.json, ModsConfig.toml)",
            ru: "Движок EdgyiOS и формат профилей ShadowRecomp (profiles.json, Default.json, ModsConfig.toml)"
        )
    }
    static var creditsRepoMarathonRecomp: String {
        pick(
            it: "Motore KronosiOS (Sonic '06 Recompiled), mod loader e codici nativi MarathonRecomp",
            en: "KronosiOS engine (Sonic '06 Recompiled), mod loader & native MarathonRecomp codes",
            es: "Motor KronosiOS (Sonic '06 Recompiled), mod loader y códigos nativos MarathonRecomp",
            fr: "Moteur KronosiOS (Sonic '06 Recompiled), mod loader et codes natifs MarathonRecomp",
            de: "KronosiOS-Engine (Sonic '06 Recompiled), Mod-Loader & native MarathonRecomp-Codes",
            pt: "Motor KronosiOS (Sonic '06 Recompiled), mod loader e códigos nativos MarathonRecomp",
            ja: "KronosiOS エンジン (Sonic '06 Recompiled)・Modローダー・MarathonRecomp ネイティブコード",
            zh: "KronosiOS 引擎 (Sonic '06 Recompiled)、Mod 加载器与原生 MarathonRecomp 代码",
            ko: "KronosiOS 엔진 (Sonic '06 Recompiled), 모드 로더 및 네이티브 MarathonRecomp 코드",
            ru: "Движок KronosiOS (Sonic '06 Recompiled), загрузчик модов и нативные коды MarathonRecomp"
        )
    }
    static var creditsRepoSAModManager: String {
        pick(
            it: "Standard mod.ini, configschema.xml, config.ini e protocolli 1-Click (shthrmm:, sonic06mm:, hedgemm:)",
            en: "mod.ini, configschema.xml, config.ini standard & 1-Click protocols (shthrmm:, sonic06mm:, hedgemm:)",
            es: "Estándar mod.ini, configschema.xml, config.ini y protocolos 1-Click (shthrmm:, sonic06mm:, hedgemm:)",
            fr: "Standard mod.ini, configschema.xml, config.ini et protocoles 1-Click (shthrmm:, sonic06mm:, hedgemm:)",
            de: "mod.ini-, configschema.xml-, config.ini-Standard & 1-Click-Protokolle (shthrmm:, sonic06mm:, hedgemm:)",
            pt: "Padrão mod.ini, configschema.xml, config.ini e protocolos 1-Click (shthrmm:, sonic06mm:, hedgemm:)",
            ja: "mod.ini・configschema.xml・config.ini 規格および 1-Click プロトコル (shthrmm: / sonic06mm: / hedgemm:)",
            zh: "mod.ini、configschema.xml、config.ini 标准与一键协议 (shthrmm:、sonic06mm:、hedgemm:)",
            ko: "mod.ini, configschema.xml, config.ini 표준 및 1-Click 프로토콜 (shthrmm:, sonic06mm:, hedgemm:)",
            ru: "Стандарты mod.ini, configschema.xml, config.ini и протоколы 1-Click (shthrmm:, sonic06mm:, hedgemm:)"
        )
    }
    static var creditsRepoITorrent: String {
        pick(
            it: "Ispirazione architetturale per il keep-alive in background e aggiornamenti Dynamic Island in tempo reale",
            en: "Architectural inspiration for background download keep-alive & real-time Dynamic Island updates",
            es: "Inspiración arquitectónica para mantener descargas en segundo plano y Dynamic Island en tiempo real",
            fr: "Inspiration architecturale pour le maintien en arrière-plan et Dynamic Island en temps réel",
            de: "Architektur-Inspiration für Hintergrund-Keep-Alive & Echtzeit-Dynamic-Island-Updates",
            pt: "Inspiração arquitetural para keep-alive em segundo plano e Dynamic Island em tempo real",
            ja: "バックグラウンド継続処理およびリアルタイム Dynamic Island 更新の設計着想",
            zh: "后台下载保活与灵动岛实时进度更新架构灵感来源",
            ko: "백그라운드 다운로드 유지 및 실시간 Dynamic Island 업데이트 아키텍처 영감",
            ru: "Архитектурная идея фонового keep-alive и обновлений Dynamic Island в реальном времени"
        )
    }
    static var creditsRepoGameBanana: String {
        pick(
            it: "Cataloghi live ShadowRecomp (26416) e MarathonRecomp / Sonic '06 (23176, 6836), screenshot e download",
            en: "Live ShadowRecomp (26416) & MarathonRecomp / Sonic '06 (23176, 6836) catalogs, previews & downloads",
            es: "Catálogos en vivo ShadowRecomp (26416) y MarathonRecomp / Sonic '06 (23176, 6836), capturas y descargas",
            fr: "Catalogues en direct ShadowRecomp (26416) et MarathonRecomp / Sonic '06 (23176, 6836), aperçus et téléchargements",
            de: "Live-Kataloge für ShadowRecomp (26416) & MarathonRecomp / Sonic '06 (23176, 6836), Vorschauen & Downloads",
            pt: "Catálogos ao vivo ShadowRecomp (26416) e MarathonRecomp / Sonic '06 (23176, 6836), capturas e downloads",
            ja: "ShadowRecomp (26416) と MarathonRecomp / Sonic '06 (23176, 6836) ライブカタログ・ダウンロード",
            zh: "ShadowRecomp (26416) 与 MarathonRecomp / Sonic '06 (23176, 6836) 实时目录、预览与下载",
            ko: "ShadowRecomp (26416) 및 MarathonRecomp / Sonic '06 (23176, 6836) 실시간 카탈로그 및 다운로드",
            ru: "Онлайн-каталоги ShadowRecomp (26416) и MarathonRecomp / Sonic '06 (23176, 6836), превью и загрузки"
        )
    }
    static var creditsLibrariesTitle: String {
        pick(
            it: "Librerie e Tecnologie Utilizzate",
            en: "Libraries & Technologies Used",
            es: "Librerías y Tecnologías Utilizadas",
            fr: "Bibliothèques et Technologies Utilisées",
            de: "Verwendete Bibliotheken & Technologien",
            pt: "Bibliotecas e Tecnologias Utilizadas",
            ja: "使用ライブラリ・技術",
            zh: "使用的开源库与技术",
            ko: "사용된 라이브러리 및 기술",
            ru: "Использованные библиотеки и технологии"
        )
    }
    static var creditsLibPlzma: String {
        pick(
            it: "Decompressione nativa archivi .7z (LZMA / LZMA2) su iOS",
            en: "Native .7z (LZMA / LZMA2) archive decompression on iOS",
            es: "Descompresión nativa de archivos .7z (LZMA / LZMA2) en iOS",
            fr: "Décompression native des archives .7z (LZMA / LZMA2) sur iOS",
            de: "Native .7z-Archiv-Entpackung (LZMA / LZMA2) auf iOS",
            pt: "Descompressão nativa de arquivos .7z (LZMA / LZMA2) no iOS",
            ja: "iOS 向けネイティブ .7z (LZMA / LZMA2) 解凍ライブラリ",
            zh: "iOS 原生 .7z (LZMA / LZMA2) 压缩包解压",
            ko: "iOS 네이티브 .7z (LZMA / LZMA2) 압축 해제",
            ru: "Нативная распаковка архивов .7z (LZMA / LZMA2) на iOS"
        )
    }
    static var creditsLibUnrar: String {
        pick(
            it: "Decompressione nativa archivi .rar (RAR4 / RAR5) su iOS (sola decompressione)",
            en: "Native .rar (RAR4 / RAR5) archive decompression on iOS (decompression-only)",
            es: "Descompresión nativa de archivos .rar (RAR4 / RAR5) en iOS (solo descompresión)",
            fr: "Décompression native des archives .rar (RAR4 / RAR5) sur iOS (décompression seule)",
            de: "Native .rar-Entpackung (RAR4 / RAR5) auf iOS (nur Dekompression)",
            pt: "Descompressão nativa de arquivos .rar (RAR4 / RAR5) no iOS (apenas descompressão)",
            ja: "iOS 向けネイティブ .rar (RAR4 / RAR5) 解凍（展開専用）",
            zh: "iOS 原生 .rar (RAR4 / RAR5) 压缩包解压（仅限解压）",
            ko: "iOS 네이티브 .rar (RAR4 / RAR5) 압축 해제 (압축 해제 전용)",
            ru: "Нативная распаковка .rar (RAR4 / RAR5) на iOS (только распаковка)"
        )
    }
    static var creditsLibAppleFrameworks: String {
        pick(
            it: "Interfaccia nativa iOS, URLSession in background e Dynamic Island",
            en: "Native iOS interface, background URLSession & Dynamic Island",
            es: "Interfaz nativa de iOS, URLSession en segundo plano y Dynamic Island",
            fr: "Interface iOS native, URLSession en arrière-plan et Dynamic Island",
            de: "Native iOS-Oberfläche, Hintergrund-URLSession & Dynamic Island",
            pt: "Interface nativa iOS, URLSession em segundo plano e Dynamic Island",
            ja: "ネイティブ iOS UI、バックグラウンド URLSession、Dynamic Island",
            zh: "原生 iOS 界面、后台 URLSession 与灵动岛实时活动",
            ko: "네이티브 iOS UI, 백그라운드 URLSession 및 Dynamic Island",
            ru: "Нативный интерфейс iOS, фоновый URLSession и Dynamic Island"
        )
    }
    static var creditsLibBuildTools: String {
        pick(
            it: "Musica menu originale (Google Flow Music), sviluppo assistito (Google AI Studio) e build cloud IPA",
            en: "Original menu music (Google Flow Music), AI-assisted development (Google AI Studio) & cloud IPA builds",
            es: "Música original del menú (Google Flow Music), desarrollo con Google AI Studio y compilación IPA en la nube",
            fr: "Musique originale du menu (Google Flow Music), développement avec Google AI Studio et builds IPA cloud",
            de: "Originale Menümusik (Google Flow Music), Entwicklung mit Google AI Studio & Cloud-IPA-Builds",
            pt: "Música original do menu (Google Flow Music), desenvolvimento com Google AI Studio e builds IPA na nuvem",
            ja: "オリジナルBGM（Google Flow Music）・Google AI Studio 共同開発・クラウド IPA ビルド",
            zh: "原创菜单配乐（Google Flow Music）、Google AI Studio 协作开发与云端 IPA 构建",
            ko: "오리지널 메뉴 BGM (Google Flow Music), Google AI Studio 협업 개발 및 클라우드 IPA 빌드",
            ru: "Оригинальная музыка меню (Google Flow Music), разработка с Google AI Studio и облачная сборка IPA"
        )
    }
    static var creditsFooter: String {
        pick(
            it: "Creato con ❤️ da hiperema",
            en: "Made with ❤️ by hiperema",
            es: "Creado con ❤️ por hiperema",
            fr: "Créé avec ❤️ par hiperema",
            de: "Mit ❤️ erstellt von hiperema",
            pt: "Criado com ❤️ por hiperema",
            ja: "hiperema が ❤️ を込めて制作",
            zh: "由 hiperema 用 ❤️ 打造",
            ko: "hiperema가 ❤️를 담아 제작",
            ru: "Создано с ❤️ от hiperema"
        )
    }

    // MARK: - Diagnostic Logs
    static var diagnosticLogsBtn: String {
        pick(
            it: "Log Diagnostici",
            en: "Diagnostic Logs",
            es: "Registro de Diagnóstico",
            fr: "Journaux de Diagnostic",
            de: "Diagnose-Protokoll",
            pt: "Logs de Diagnóstico",
            ja: "診断ログ",
            zh: "诊断日志",
            ko: "진단 로그",
            ru: "Журнал диагностики"
        )
    }
    static var diagnosticLogsSubtitle: String {
        pick(
            it: "Dynamic Island, background e coda download (.log)",
            en: "Dynamic Island, background & download queue (.log)",
            es: "Dynamic Island, segundo plano y cola (.log)",
            fr: "Dynamic Island, arrière-plan et file (.log)",
            de: "Dynamic Island, Hintergrund & Warteschlange (.log)",
            pt: "Dynamic Island, segundo plano e fila (.log)",
            ja: "Dynamic Island・バックグラウンド・キュー (.log)",
            zh: "灵动岛、后台与下载队列 (.log)",
            ko: "Dynamic Island, 백그라운드 및 대기열 (.log)",
            ru: "Dynamic Island, фон и очередь загрузок (.log)"
        )
    }
    static var shareLogBtn: String {
        pick(
            it: "Esporta / Invia .log",
            en: "Export / Share .log",
            es: "Exportar / Enviar .log",
            fr: "Exporter / Partager .log",
            de: "Exportieren / Teilen .log",
            pt: "Exportar / Enviar .log",
            ja: ".log を書き出す / 共有",
            zh: "导出 / 分享 .log",
            ko: ".log 내보내기 / 공유",
            ru: "Экспорт / Отправить .log"
        )
    }
    static var copyLogBtn: String {
        pick(
            it: "Copia",
            en: "Copy",
            es: "Copiar",
            fr: "Copier",
            de: "Kopieren",
            pt: "Copiar",
            ja: "コピー",
            zh: "复制",
            ko: "복사",
            ru: "Копировать"
        )
    }
    static var copiedLogBtn: String {
        pick(
            it: "Copiato!",
            en: "Copied!",
            es: "¡Copiado!",
            fr: "Copié !",
            de: "Kopiert!",
            pt: "Copiado!",
            ja: "コピー済み",
            zh: "已复制!",
            ko: "복사됨!",
            ru: "Скопировано!"
        )
    }
    static var refreshLogBtn: String {
        pick(
            it: "Aggiorna",
            en: "Refresh",
            es: "Actualizar",
            fr: "Actualiser",
            de: "Aktualisieren",
            pt: "Atualizar",
            ja: "更新",
            zh: "刷新",
            ko: "새로고침",
            ru: "Обновить"
        )
    }
    static var emptyLogPlaceholder: String {
        pick(
            it: "Nessun evento registrato ancora.",
            en: "No events recorded yet.",
            es: "Aún no hay eventos registrados.",
            fr: "Aucun événement enregistré pour le moment.",
            de: "Noch keine Ereignisse aufgezeichnet.",
            pt: "Nenhum evento registrado ainda.",
            ja: "まだログイベントはありません。",
            zh: "暂无日志记录。",
            ko: "아직 기록된 이벤트가 없습니다.",
            ru: "Событий пока нет."
        )
    }

    // MARK: - ShadowRecomp Built-in Codes
    static func defaultShadowCodes() -> [ShadowCodeRecord] {
        [
            ShadowCodeRecord(
                id: "QuickBoot",
                name: pick(it: "Avvio Rapido (Quick Boot)", en: "Quick Boot", es: "Inicio Rápido", fr: "Démarrage Rapide", de: "Schnellstart", pt: "Início Rápido", ja: "クイックブート"),
                category: pick(it: "Qualità della vita", en: "Quality of Life", es: "Calidad de vida", fr: "Confort", de: "Komfort", pt: "Qualidade de vida", ja: "快適化"),
                descriptionText: pick(it: "Salta i loghi iniziali e carica subito il menu principale.", en: "Skips startup logos and loads straight to the main menu.", es: "Omite los logos iniciales y carga el menú principal.", fr: "Passe les logos de démarrage vers le menu principal.", de: "Überspringt Startlogos direkt zum Hauptmenü.", pt: "Pula os logos iniciais direto para o menu principal.", ja: "起動ロゴをスキップしてメインメニューへ進みます。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "InfiniteLives",
                name: pick(it: "Vite Infinite", en: "Infinite Lives", es: "Vidas Infinitas", fr: "Vies Infinies", de: "Unendlich Leben", pt: "Vidas Infinitas", ja: "残機無限"),
                category: "Gameplay",
                descriptionText: pick(it: "Mantiene costanti le vite di Shadow durante tutta la partita.", en: "Keeps Shadow's life count constant throughout gameplay.", es: "Mantiene constantes las vidas de Shadow.", fr: "Garde les vies de Shadow constantes.", de: "Hält Shadows Leben dauerhaft konstant.", pt: "Mantém as vidas do Shadow constantes.", ja: "シャドウの残機が減らなくなります。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "InfiniteAmmo",
                name: pick(it: "Munizioni Infinite", en: "Infinite Ammo", es: "Munición Infinita", fr: "Munitions Infinies", de: "Unendlich Munition", pt: "Munição Infinita", ja: "弾薬無限"),
                category: "Gameplay",
                descriptionText: pick(it: "Le armi equipaggiate non consumano mai colpi.", en: "Equipped weapons never consume ammo.", es: "Las armas equipadas nunca consumen balas.", fr: "Les armes équipées ne consomment jamais de munitions.", de: "Ausgerüstete Waffen verbrauchen keine Munition.", pt: "Armas equipadas nunca consomem munição.", ja: "装備した武器の弾薬が減りません。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "AllStagesUnlocked",
                name: pick(it: "Tutti gli Stage Sbloccati", en: "All Stages Unlocked", es: "Todos los Niveles Desbloqueados", fr: "Tous les Niveaux Débloqués", de: "Alle Level freigeschaltet", pt: "Todas as Fases Desbloqueadas", ja: "全ステージ解放"),
                category: "Gameplay",
                descriptionText: pick(it: "Rende subito selezionabili tutti gli stage in Select Mode.", en: "Makes every stage immediately playable in Select Mode.", es: "Permite elegir todos los niveles en Select Mode.", fr: "Rend tous les niveaux jouables dans Select Mode.", de: "Schaltet alle Level sofort im Select Mode frei.", pt: "Libera todas as fases no Select Mode.", ja: "セレクトモードで全ステージを選択可能にします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "EasyLastStoryUnlock",
                name: pick(it: "Sblocco Rapido Last Story", en: "Easy Last Story Unlock", es: "Desbloqueo Rápido Last Story", fr: "Déblocage Rapide Last Story", de: "Last Story sofort freischalten", pt: "Desbloqueio Rápido Last Story", ja: "ラストストーリー簡単解放"),
                category: pick(it: "Qualità della vita", en: "Quality of Life", es: "Calidad de vida", fr: "Confort", de: "Komfort", pt: "Qualidade de vida", ja: "快適化"),
                descriptionText: pick(it: "Sblocca la Last Story senza completare tutti i 10 finali.", en: "Unlocks Last Story without completing all 10 endings.", es: "Desbloquea Last Story sin completar los 10 finales.", fr: "Débloque la Last Story sans finir les 10 fins.", de: "Schaltet Last Story ohne alle 10 Enden frei.", pt: "Desbloqueia a Last Story sem fazer os 10 finais.", ja: "10エンディング未達成でもラストストーリーを解放します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "FillChaosControlGaugeOnInput",
                name: pick(it: "Ricarica Chaos Control", en: "Fill Chaos Control Gauge", es: "Recargar Chaos Control", fr: "Remplir Chaos Control", de: "Chaos Control auffüllen", pt: "Encher Barra Chaos Control", ja: "カオスコントロールゲージ回復"),
                category: "Gameplay",
                descriptionText: pick(it: "Permette di riempire la barra Hero (Chaos Control).", en: "Fills the Hero gauge (Chaos Control) on input.", es: "Llena la barra Hero (Chaos Control).", fr: "Remplit la jauge Hero (Chaos Control).", de: "Füllt die Hero-Leiste (Chaos Control).", pt: "Enche a barra Hero (Chaos Control).", ja: "ヒーローゲージ（カオスコントロール）を回復します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "FillChaosBlastGaugeOnInput",
                name: pick(it: "Ricarica Chaos Blast", en: "Fill Chaos Blast Gauge", es: "Recargar Chaos Blast", fr: "Remplir Chaos Blast", de: "Chaos Blast auffüllen", pt: "Encher Barra Chaos Blast", ja: "カオスブラストゲージ回復"),
                category: "Gameplay",
                descriptionText: pick(it: "Permette di riempire la barra Dark (Chaos Blast).", en: "Fills the Dark gauge (Chaos Blast) on input.", es: "Llena la barra Dark (Chaos Blast).", fr: "Remplit la jauge Dark (Chaos Blast).", de: "Füllt die Dark-Leiste (Chaos Blast).", pt: "Enche a barra Dark (Chaos Blast).", ja: "ダークゲージ（カオスブラスト）を回復します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "AllPartnersCanHomingAttack",
                name: pick(it: "Homing Attack per Tutti i Partner", en: "All Partners Can Homing Attack", es: "Homing Attack para Todos los Compañeros", fr: "Homing Attack pour Tous les Partenaires", de: "Homing Attack für alle Partner", pt: "Homing Attack para Todos os Parceiros", ja: "全パートナーのホーミングアタック有効"),
                category: "Gameplay",
                descriptionText: pick(it: "Consente a tutti i partner di eseguire l'Homing Attack.", en: "Allows every partner character to perform a Homing Attack.", es: "Permite que todos los compañeros usen Homing Attack.", fr: "Permet à tous les partenaires d'effectuer un Homing Attack.", de: "Ermöglicht allen Partnern den Homing Attack.", pt: "Permite que todos os parceiros façam Homing Attack.", ja: "すべてのパートナーがホーミングアタックを使えます。"),
                enabled: false
            )
        ]
    }

    // MARK: - MarathonRecomp (KronosiOS / Sonic '06) Built-in Codes from config_def.h
    static func defaultMarathonCodes() -> [ShadowCodeRecord] {
        [
            ShadowCodeRecord(
                id: "BootDirectlyToTitle",
                name: pick(it: "Avvio Diretto al Titolo", en: "Boot Directly to Title", es: "Iniciar directo al Título", fr: "Démarrer directement au Titre", de: "Direkt zum Titelbildschirm", pt: "Iniciar direto no Título", ja: "タイトル画面へ直行", zh: "直接启动至标题画面", ko: "타이틀 화면으로 바로 시작", ru: "Сразу к титульному экрану"),
                category: pick(it: "Qualità della vita", en: "Quality of Life", es: "Calidad de vida", fr: "Confort", de: "Komfort", pt: "Qualidade de vida", ja: "快適化"),
                descriptionText: pick(it: "Salta i loghi iniziali e il filmato introduttivo all'avvio di Sonic '06.", en: "Skips startup logos and intro FMV straight to the Sonic '06 title screen.", es: "Omite los logos iniciales y el video introductorio de Sonic '06.", fr: "Passe les logos de démarrage et l'intro de Sonic '06.", de: "Überspringt Startlogos und Intro direkt zum Titelbildschirm.", pt: "Pula os logos iniciais e o vídeo de abertura de Sonic '06.", ja: "起動ロゴとイントロ映像をスキップします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "DisableLives",
                name: pick(it: "Disattiva Vite (Vite Infinite)", en: "Disable Lives (Infinite Lives)", es: "Desactivar Vidas (Vidas Infinitas)", fr: "Désactiver les Vies (Vies Infinies)", de: "Leben deaktivieren (Unendlich Leben)", pt: "Desativar Vidas (Vidas Infinitas)", ja: "残機消費なし（残機無限）", zh: "禁用生命消耗（无限生命）", ko: "목숨 비활성화 (무한 목숨)", ru: "Отключить жизни (Бесконечные)"),
                category: "Gameplay",
                descriptionText: pick(it: "Rimuove il limite delle vite evitando Game Over durante gli stage.", en: "Disables the life counter so you never lose lives or hit Game Over.", es: "Desactiva el contador de vidas para evitar Game Over.", fr: "Désactive le compteur de vies pour éviter le Game Over.", de: "Deaktiviert den Lebenszähler für unbegrenzte Versuche.", pt: "Desativa o contador de vidas evitando Game Over.", ja: "残機が減らずゲームオーバーを防ぎます。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "AlwaysHaveInvincibility",
                name: pick(it: "Invincibilità Permanente", en: "Always Have Invincibility", es: "Invencibilidad Permanente", fr: "Invincibilité Permanente", de: "Dauerhafte Unverwundbarkeit", pt: "Invencibilidade Permanente", ja: "常時無敵"),
                category: "Gameplay",
                descriptionText: pick(it: "Mantiene attivo il power-up Invincibilità senza subire danni.", en: "Keeps the Invincibility power-up permanently active.", es: "Mantiene activo el potenciador de Invencibilidad.", fr: "Garde le bonus d'invincibilité actif en permanence.", de: "Hält das Unverwundbarkeits-Power-up dauerhaft aktiv.", pt: "Mantém o power-up de Invencibilidade sempre ativo.", ja: "無敵パワーアップを常時有効にします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "AlwaysHaveHighSpeed",
                name: pick(it: "Speed Shoes Sempre Attive", en: "Always Have High Speed", es: "Velocidad Alta Permanente", fr: "Super Vitesse Permanente", de: "Dauerhafte Speed Shoes", pt: "Alta Velocidade Permanente", ja: "常時ハイスピード"),
                category: "Gameplay",
                descriptionText: pick(it: "Mantiene sempre attivo il boost di velocità delle Speed Shoes.", en: "Keeps the High Speed Shoes boost permanently active.", es: "Mantiene siempre activo el impulso de Speed Shoes.", fr: "Garde le boost de vitesse Speed Shoes actif.", de: "Hält den Speed-Shoes-Boost dauerhaft aktiv.", pt: "Mantém o bônus das Speed Shoes sempre ativo.", ja: "スピードシューズの加速を常時有効にします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "RestoreSonicActionGauge",
                name: pick(it: "Ripristina Action Gauge di Sonic", en: "Restore Sonic Action Gauge", es: "Restaurar Barra de Acción de Sonic", fr: "Restaurer la Jauge d'Action de Sonic", de: "Sonics Aktionsleiste wiederherstellen", pt: "Restaurar Barra de Ação do Sonic", ja: "ソニックのアクションゲージ復元"),
                category: "Gameplay",
                descriptionText: pick(it: "Ripristina il comportamento originale della barra Action Gauge per le gemme di Sonic.", en: "Restores Sonic's original Action Gauge behavior for Chaos Gems.", es: "Restaura el comportamiento original de la barra de acción de Sonic.", fr: "Restaure le fonctionnement original de la jauge d'action de Sonic.", de: "Stellt Sonics ursprüngliche Aktionsleiste wieder her.", pt: "Restaura o comportamento original da barra de ação do Sonic.", ja: "ソニックのアクションゲージ仕様を復元します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "RestoreHomingSpam",
                name: pick(it: "Ripristina Homing Attack Rapido", en: "Restore Homing Attack Spam", es: "Restaurar Homing Attack Rápido", fr: "Restaurer le Homing Attack Rapide", de: "Schnellen Homing Attack wiederherstellen", pt: "Restaurar Homing Attack Rápido", ja: "連続ホーミングアタック復元"),
                category: "Gameplay",
                descriptionText: pick(it: "Permette di concatenare rapidamente l'Homing Attack senza ritardo.", en: "Allows rapid consecutive Homing Attacks without cooldown.", es: "Permite encadenar Homing Attacks sin demora.", fr: "Permet d'enchaîner les Homing Attacks rapidement.", de: "Ermöglicht schnelle aufeinanderfolgende Homing Attacks.", pt: "Permite encadear Homing Attacks rapidamente.", ja: "ディレイなしで連続ホーミングアタック可能にします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "MidairControlForMachSpeed",
                name: pick(it: "Controllo Aereo Mach Speed", en: "Midair Control for Mach Speed", es: "Control Aéreo en Mach Speed", fr: "Contrôle Aérien en Mach Speed", de: "Luftkontrolle im Mach Speed", pt: "Controle Aéreo no Mach Speed", ja: "マッハスピード空中制御"),
                category: "Gameplay",
                descriptionText: pick(it: "Consente di sterzare Sonic in aria durante le sezioni Mach Speed.", en: "Enables full midair steering during Sonic's Mach Speed sections.", es: "Permite maniobrar a Sonic en el aire durante Mach Speed.", fr: "Active le contrôle aérien pendant les sections Mach Speed.", de: "Ermöglicht volle Luftkontrolle in Mach-Speed-Abschnitten.", pt: "Permite controlar Sonic no ar durante seções Mach Speed.", ja: "マッハスピード区間での空中操作を有効にします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "UnlockSnowboardControl",
                name: pick(it: "Controllo Snowboard Sbloccato", en: "Unlock Snowboard Control", es: "Desbloquear Control de Snowboard", fr: "Débloquer le Contrôle Snowboard", de: "Snowboard-Steuerung freischalten", pt: "Desbloquear Controle de Snowboard", ja: "スノーボード操作改善"),
                category: "Gameplay",
                descriptionText: pick(it: "Sblocca il controllo completo dello snowboard nelle discese di White Acropolis.", en: "Unlocks responsive full steering during snowboard segments.", es: "Desbloquea el control total durante las secciones de snowboard.", fr: "Débloque un contrôle complet en snowboard.", de: "Schaltet volle Kontrolle in Snowboard-Abschnitten frei.", pt: "Desbloqueia controle completo nos trechos de snowboard.", ja: "スノーボード区間の自由な操作を解放します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "IncreasedChaosBlastRange",
                name: pick(it: "Raggio Chaos Blast Aumentato", en: "Increased Chaos Blast Range", es: "Mayor Alcance de Chaos Blast", fr: "Portée Chaos Blast Augmentée", de: "Erhöhte Chaos-Blast-Reichweite", pt: "Alcance do Chaos Blast Aumentado", ja: "カオスブラスト範囲拡大"),
                category: "Gameplay",
                descriptionText: pick(it: "Espande il raggio d'azione del Chaos Blast di Shadow contro i nemici.", en: "Expands Shadow's Chaos Blast radius against nearby enemies.", es: "Amplía el radio de explosión del Chaos Blast de Shadow.", fr: "Étend le rayon du Chaos Blast de Shadow.", de: "Vergrößert den Radius von Shadows Chaos Blast.", pt: "Aumenta o alcance do Chaos Blast do Shadow.", ja: "シャドウのカオスブラスト効果範囲を拡大します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "RestoreContextualHUDColors",
                name: pick(it: "Colori HUD Contestuali", en: "Restore Contextual HUD Colors", es: "Restaurar Colores HUD Contextuales", fr: "Restaurer les Couleurs HUD Contextuelles", de: "Kontextuelle HUD-Farben wiederherstellen", pt: "Restaurar Cores Contextuais do HUD", ja: "HUDカラーの復元"),
                category: pick(it: "Grafica & HUD", en: "Visual & HUD", es: "Gráficos y HUD", fr: "Visuel & HUD", de: "Grafik & HUD", pt: "Visual & HUD", ja: "表示・HUD"),
                descriptionText: pick(it: "Ripristina i colori HUD dedicati per Sonic, Shadow e Silver.", en: "Restores character-specific HUD accent colors for Sonic, Shadow & Silver.", es: "Restaura los colores de HUD específicos por personaje.", fr: "Restaure les couleurs du HUD propres à chaque personnage.", de: "Stellt charakterspezifische HUD-Farben wieder her.", pt: "Restaura as cores do HUD para cada personagem.", ja: "キャラクター別のHUDカラーを復元します。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "DisableTitleInputDelay",
                name: pick(it: "Nessun Ritardo Schermata Titolo", en: "Disable Title Input Delay", es: "Sin Retraso en Pantalla de Título", fr: "Supprimer le Délai Écran Titre", de: "Titelbildschirm-Verzögerung deaktivieren", pt: "Remover Atraso na Tela de Título", ja: "タイトル入力遅延の無効化"),
                category: pick(it: "Qualità della vita", en: "Quality of Life", es: "Calidad de vida", fr: "Confort", de: "Komfort", pt: "Qualidade de vida", ja: "快適化"),
                descriptionText: pick(it: "Rimuove l'attesa forzata prima di poter premere Start nella schermata iniziale.", en: "Removes the forced wait before pressing Start on the title screen.", es: "Elimina la espera antes de poder pulsar Start.", fr: "Supprime l'attente avant d'appuyer sur Start.", de: "Entfernt die Wartezeit vor dem Drücken von Start.", pt: "Remove a espera antes de apertar Start na tela de título.", ja: "タイトル画面の入力待ち時間をなくします。"),
                enabled: false
            ),
            ShadowCodeRecord(
                id: "EnableDebugMode",
                name: pick(it: "Modalità Debug (Stage Select)", en: "Enable Debug Mode", es: "Activar Modo Debug", fr: "Activer le Mode Debug", de: "Debug-Modus aktivieren", pt: "Ativar Modo Debug", ja: "デバッグモード有効化"),
                category: "Debug",
                descriptionText: pick(it: "Attiva i menu di debug e selezione rapida degli stage di MarathonRecomp.", en: "Enables MarathonRecomp developer debug overlays and stage tools.", es: "Activa las herramientas de depuración y selección de fases.", fr: "Active les menus de débogage et outils de stage.", de: "Aktiviert MarathonRecomp-Debug-Menüs und Stage-Tools.", pt: "Ativa menus de debug e seleção rápida de fases.", ja: "MarathonRecompのデバッグ機能を有効にします。"),
                enabled: false
            )
        ]
    }

    static func defaultCodes(for game: ManagedGameID) -> [ShadowCodeRecord] {
        switch game {
        case .edgyios: return defaultShadowCodes()
        case .kronosios: return defaultMarathonCodes()
        }
    }
}
