## SonicModiOS v1.0.0 — Sonic iOS Mod Manager (LiveContainer Edition)

Mod Manager nativo iOS con interfaccia ispirata a **Sonic Adventure 1** progettato per **EdgyiOS** (`FoxWorkshop/ShadowRecomp` + compatibilità SA Mod Manager) e i futuri porting Sonic su iOS tramite **LiveContainer**.

### Funzionalità incluse
- Selezione della cartella `ShadowRecomp` di EdgyiOS o riconoscimento tramite file marcatore (`config.toml`, `default.xbe`, `Default.json`, `profiles.json`, `ModsConfig.toml`).
- Backup automatico dei file originali in `mods/.modloader/backups/` prima di ogni sovrascrittura, con ripristino rapido in un tocco.
- Catalogo integrato **GameBanana** (`Shadow the Hedgehog PC`, ID `26416` e Hub Classico `6218`) con download e scompattazione automatica `.zip` direttamente in `mods/`.
- Importazione manuale di archivi `.zip` o cartelle mod dall'app File di iOS, gestione ordine di priorità, avviso automatico per file `.dll` Windows su iOS arm64 e scheda **Codici** integrati ShadowRecomp.
- Salvataggio pulito in formato `profiles.json`, `Default.json` e `ModsConfig.toml` senza avvio diretto del gioco (compatibile al 100% con LiveContainer).
