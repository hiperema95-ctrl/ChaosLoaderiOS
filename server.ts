import express from 'express';
import path from 'path';
import {fileURLToPath} from 'url';
import {createServer as createViteServer} from 'vite';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const ALLOWED_GAME_IDS = new Set([26416, 6218, 23176, 6836]);

interface GbImage {
  _sBaseUrl?: string;
  _sFile220?: string;
  _sFile530?: string;
  _sFile?: string;
}

interface GbRawRecord {
  _idRow?: number;
  _sModelName?: string;
  _sName?: string;
  _sProfileUrl?: string;
  _tsDateAdded?: number;
  _tsDateModified?: number;
  _nLikeCount?: number;
  _nViewCount?: number;
  _bHasFiles?: boolean;
  _bHasContentRatings?: boolean;
  _aSubmitter?: {_sName?: string; _sProfileUrl?: string};
  _aRootCategory?: {_sName?: string};
  _aPreviewMedia?: {_aImages?: GbImage[]};
  _sVersion?: string;
}

function normalizeGbRecord(r: GbRawRecord) {
  const firstImg = r._aPreviewMedia?._aImages?.[0];
  let thumbnailUrl = '';
  if (firstImg?._sBaseUrl) {
    const file = firstImg._sFile530 || firstImg._sFile220 || firstImg._sFile || '';
    if (file) thumbnailUrl = `${firstImg._sBaseUrl}/${file}`;
  }

  return {
    id: r._idRow ?? 0,
    modelName: r._sModelName ?? 'Mod',
    name: r._sName ?? 'Mod senza titolo',
    author: r._aSubmitter?._sName ?? 'Community',
    category: r._aRootCategory?._sName ?? 'Altro',
    version: r._sVersion ?? '1.0',
    likes: r._nLikeCount ?? 0,
    views: r._nViewCount ?? 0,
    dateAdded: r._tsDateAdded ? new Date(r._tsDateAdded * 1000).toISOString() : new Date().toISOString(),
    thumbnailUrl,
    profileUrl: r._sProfileUrl ?? `https://gamebanana.com/mods/${r._idRow ?? 0}`,
    hasFiles: r._bHasFiles !== false,
  };
}

async function startServer() {
  const app = express();
  const PORT = 3000;

  app.use(express.json({limit: '2mb'}));

  // GameBanana v11 Mod Index & Direct Lookup Proxy (supports EdgyiOS 26416 & KronosiOS 23176+6836)
  app.get('/api/gamebanana/mods', async (req, res) => {
    const rawGameIdsParam = typeof req.query.gameIds === 'string' ? req.query.gameIds : '';
    const parsedGameIds = rawGameIdsParam
      .split(',')
      .map((v) => Number(v.trim()))
      .filter((n) => ALLOWED_GAME_IDS.has(n));
    const rawGameId = Number(req.query.gameId ?? 26416);
    const primaryGameId = ALLOWED_GAME_IDS.has(rawGameId) ? rawGameId : 26416;
    const gameIds = parsedGameIds.length > 0 ? Array.from(new Set(parsedGameIds)) : [primaryGameId];
    const page = Math.max(1, Math.min(20, Number(req.query.page ?? 1) || 1));
    const perPage = Math.max(10, Math.min(50, Number(req.query.perPage ?? 50) || 50));
    const search = typeof req.query.search === 'string' ? req.query.search.trim().slice(0, 140) : '';
    const sortParam = typeof req.query.sort === 'string' ? req.query.sort : 'popular';

    const sortMap: Record<string, string> = {
      popular: 'Generic_MostDownloaded',
      liked: 'Generic_MostLiked',
      newest: 'Generic_Newest',
      updated: 'Generic_LatestUpdated',
      default: 'Generic_MostDownloaded',
    };
    const gbSort = sortMap[sortParam] ?? 'Generic_MostDownloaded';

    const fetchSingleCatalog = async (gid: number, targetPage: number) => {
      let apiUrl: string;
      if (search.length >= 2) {
        const params = new URLSearchParams({
          _sSearchString: search,
          _idGameRow: String(gid),
          _nPage: String(targetPage),
          _nPerpage: String(perPage),
          _sModelName: 'Mod',
        });
        apiUrl = `https://gamebanana.com/apiv11/Util/Search/Results?${params.toString()}`;
      } else {
        const params = new URLSearchParams({
          _nPage: String(targetPage),
          _nPerpage: String(perPage),
          _sSort: gbSort,
        });
        params.set('_aFilters[Generic_Game]', String(gid));
        apiUrl = `https://gamebanana.com/apiv11/Mod/Index?${params.toString()}`;
      }

      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 10000);
      const upstream = await fetch(apiUrl, {
        headers: {'User-Agent': 'ChaosLoaderiOS/1.0 (+EdgyiOS +KronosiOS)'},
        signal: controller.signal,
      });
      clearTimeout(timeout);

      if (!upstream.ok) {
        throw new Error(`HTTP ${upstream.status}`);
      }

      const data = (await upstream.json()) as {
        _aRecords?: GbRawRecord[];
        _aMetadata?: {_nRecordCount?: number; _bIsComplete?: boolean};
      };

      const records = (data._aRecords ?? [])
        .filter((r) => r._sModelName === 'Mod' || r._sModelName === 'Sound' || !r._sModelName)
        .map(normalizeGbRecord);

      return {
        records,
        totalCount: data._aMetadata?._nRecordCount ?? records.length,
        isComplete: data._aMetadata?._bIsComplete ?? true,
      };
    };

    try {
      // Direct GameBanana URL or numeric Mod ID lookup (e.g. "741459" or "https://gamebanana.com/mods/741459")
      const directIdMatch = search.match(/^(?:https?:\/\/(?:www\.)?gamebanana\.com\/(?:mods|sounds)\/)?(\d+)(?:\/.*)?$/i);
      if (directIdMatch) {
        const directId = Number(directIdMatch[1]);
        const isSound = /\/sounds\//i.test(search);
        const model = isSound ? 'Sound' : 'Mod';
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 9000);
        const upstream = await fetch(`https://gamebanana.com/apiv11/${model}/${directId}/ProfilePage`, {
          headers: {'User-Agent': 'ChaosLoaderiOS/1.0 (+EdgyiOS +KronosiOS)'},
          signal: controller.signal,
        });
        clearTimeout(timeout);

        if (upstream.ok) {
          const raw = (await upstream.json()) as GbRawRecord & {_aCategory?: {_sName?: string}};
          const record = normalizeGbRecord({
            ...raw,
            _idRow: raw._idRow ?? directId,
            _sModelName: model,
            _aRootCategory: raw._aRootCategory ?? raw._aCategory,
          });
          res.json({
            gameId: gameIds[0],
            page: 1,
            totalCount: 1,
            isComplete: true,
            records: [record],
          });
          return;
        }
      }

      // On page 1 (or search), query all configured catalogs in parallel & deduplicate;
      // on page 2+, paginate the larger primary/secondary catalog(s) cleanly.
      const targets = page === 1 || search.length >= 2 ? gameIds : [gameIds[gameIds.length - 1]];
      const settled = await Promise.allSettled(targets.map((gid) => fetchSingleCatalog(gid, page)));
      const fulfilled = settled
        .filter((r): r is PromiseFulfilledResult<Awaited<ReturnType<typeof fetchSingleCatalog>>> => r.status === 'fulfilled')
        .map((r) => r.value);

      if (fulfilled.length === 0) {
        res.status(502).json({error: 'GameBanana non raggiungibile in questo momento.'});
        return;
      }

      const seenIds = new Set<number>();
      const mergedRecords: ReturnType<typeof normalizeGbRecord>[] = [];
      let totalCount = 0;
      let isComplete = true;

      for (const batch of fulfilled) {
        totalCount += batch.totalCount;
        if (!batch.isComplete) isComplete = false;
        for (const rec of batch.records) {
          if (!seenIds.has(rec.id)) {
            seenIds.add(rec.id);
            mergedRecords.push(rec);
          }
        }
      }

      res.json({
        gameId: gameIds[0],
        gameIds,
        page,
        totalCount: Math.max(totalCount, mergedRecords.length),
        isComplete,
        records: mergedRecords,
      });
    } catch (err) {
      res.status(502).json({
        error: 'Impossibile raggiungere GameBanana in questo momento.',
        detail: err instanceof Error ? err.message : 'Network error',
      });
    }
  });

  // GameBanana v11 Mod Detail & Files Proxy
  app.get('/api/gamebanana/mod/:id', async (req, res) => {
    const id = Number(req.params.id);
    const model = req.query.model === 'Sound' ? 'Sound' : 'Mod';
    if (!Number.isInteger(id) || id <= 0) {
      res.status(400).json({error: 'ID mod non valido.'});
      return;
    }

    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 8000);
      const upstream = await fetch(`https://gamebanana.com/apiv11/${model}/${id}/ProfilePage`, {
        headers: {'User-Agent': 'SonicIOSModManager/1.0 (+EdgyiOS LiveContainer)'},
        signal: controller.signal,
      });
      clearTimeout(timeout);

      if (!upstream.ok) {
        res.status(502).json({error: `GameBanana ha risposto con stato ${upstream.status}`});
        return;
      }

      const raw = (await upstream.json()) as Record<string, unknown>;
      const rawFiles = Array.isArray(raw._aFiles) ? (raw._aFiles as Array<Record<string, unknown>>) : [];
      const files = rawFiles.map((f) => {
        const fname = String(f._sFile ?? 'mod.zip');
        const low = fname.toLowerCase();
        return {
          id: Number(f._idRow ?? 0),
          filename: fname,
          filesize: Number(f._nFilesize ?? 0),
          description: String(f._sDescription ?? ''),
          downloadUrl: String(f._sDownloadUrl ?? ''),
          downloadCount: Number(f._nDownloadCount ?? 0),
          md5: String(f._sMd5Checksum ?? ''),
          isZip: low.endsWith('.zip'),
          isSevenZip: low.endsWith('.7z'),
          isRar: low.endsWith('.rar'),
          mayContainDll: low.includes('dll'),
        };
      });

      const rawMedia = raw._aPreviewMedia as {_aImages?: GbImage[]} | undefined;
      const screenshots = (rawMedia?._aImages ?? [])
        .map((img) => (img._sBaseUrl && (img._sFile530 || img._sFile) ? `${img._sBaseUrl}/${img._sFile530 || img._sFile}` : ''))
        .filter(Boolean);

      const rawSubmitter = raw._aSubmitter as {_sName?: string} | undefined;
      const rawCategory = raw._aCategory as {_sName?: string} | undefined;

      // Strip HTML tags safely for clean plain-text summary
      const rawText = String(raw._sText ?? raw._sDescription ?? '');
      const cleanDescription = rawText
        .replace(/<br\s*\/?>/gi, '\n')
        .replace(/<\/p>/gi, '\n\n')
        .replace(/<[^>]+>/g, '')
        .replace(/&nbsp;/g, ' ')
        .replace(/&amp;/g, '&')
        .replace(/&quot;/g, '"')
        .replace(/&#039;/g, "'")
        .trim();

      res.json({
        id,
        modelName: model,
        name: String(raw._sName ?? 'Mod'),
        author: rawSubmitter?._sName ?? 'Community',
        category: rawCategory?._sName ?? 'Mod',
        version: String(raw._sVersion ?? '1.0'),
        description: cleanDescription || 'Nessuna descrizione disponibile su GameBanana.',
        profileUrl: String(raw._sProfileUrl ?? `https://gamebanana.com/mods/${id}`),
        likes: Number(raw._nLikeCount ?? 0),
        views: Number(raw._nViewCount ?? 0),
        screenshots,
        files,
      });
    } catch (err) {
      res.status(502).json({
        error: 'Errore durante il caricamento dei dettagli da GameBanana.',
        detail: err instanceof Error ? err.message : 'Network error',
      });
    }
  });

  // Allowlisted GameBanana streaming archive download proxy (preserves Content-Length for live % progress)
  app.get('/api/gamebanana/download', async (req, res) => {
    const targetUrl = typeof req.query.url === 'string' ? req.query.url : '';
    let parsed: URL;
    try {
      parsed = new URL(targetUrl);
    } catch {
      res.status(400).json({error: 'URL di download non valido.'});
      return;
    }

    const allowedHosts = new Set(['gamebanana.com', 'files.gamebanana.com']);
    if (parsed.protocol !== 'https:' || !allowedHosts.has(parsed.hostname)) {
      res.status(403).json({error: 'Dominio di download non consentito.'});
      return;
    }

    const controller = new AbortController();
    req.on('close', () => {
      if (!res.writableEnded) controller.abort();
    });

    try {
      const upstream = await fetch(parsed.toString(), {
        headers: {'User-Agent': 'SonicIOSModManager/1.2 (+EdgyiOS)'},
        redirect: 'follow',
        signal: controller.signal,
      });

      if (!upstream.ok || !upstream.body) {
        res.status(502).json({error: `Download fallito (${upstream.status})`});
        return;
      }

      const contentLength = Number(upstream.headers.get('content-length') ?? 0);
      if (contentLength > 350 * 1024 * 1024) {
        res.status(413).json({error: 'Archivio oltre il limite di 350 MB.'});
        return;
      }

      res.setHeader('Content-Type', upstream.headers.get('content-type') || 'application/octet-stream');
      if (contentLength > 0) {
        res.setHeader('Content-Length', String(contentLength));
        res.setHeader('X-Archive-Size', String(contentLength));
      }

      const reader = upstream.body.getReader();
      while (true) {
        const {done, value} = await reader.read();
        if (done) break;
        if (value) {
          if (!res.write(Buffer.from(value))) {
            await new Promise<void>((resolve) => res.once('drain', resolve));
          }
        }
      }
      res.end();
    } catch (err) {
      if (!res.headersSent) {
        res.status(502).json({
          error: 'Download archivio interrotto.',
          detail: err instanceof Error ? err.message : 'Download error',
        });
      } else {
        res.end();
      }
    }
  });

  // EdgyiOS GitHub metadata check
  app.get('/api/edgyios/info', async (_req, res) => {
    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 5000);
      const upstream = await fetch('https://api.github.com/repos/hiperema95-ctrl/edgyios', {
        headers: {'User-Agent': 'SonicIOSModManager/1.0'},
        signal: controller.signal,
      });
      clearTimeout(timeout);
      if (!upstream.ok) {
        res.json({repo: 'hiperema95-ctrl/edgyios', version: '1.0.1', status: 'cached'});
        return;
      }
      const data = (await upstream.json()) as {
        full_name?: string;
        stargazers_count?: number;
        updated_at?: string;
        html_url?: string;
      };
      res.json({
        repo: data.full_name ?? 'hiperema95-ctrl/edgyios',
        stars: data.stargazers_count ?? 0,
        updatedAt: data.updated_at ?? null,
        url: data.html_url ?? 'https://github.com/hiperema95-ctrl/edgyios',
        status: 'live',
      });
    } catch {
      res.json({
        repo: 'hiperema95-ctrl/edgyios',
        url: 'https://github.com/hiperema95-ctrl/edgyios',
        status: 'cached',
      });
    }
  });

  // KronosiOS GitHub metadata check
  app.get('/api/kronosios/info', async (_req, res) => {
    try {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 5000);
      const upstream = await fetch('https://api.github.com/repos/hiperema95-ctrl/KronosiOS', {
        headers: {'User-Agent': 'ChaosLoaderiOS/1.0'},
        signal: controller.signal,
      });
      clearTimeout(timeout);
      if (!upstream.ok) {
        res.json({repo: 'hiperema95-ctrl/KronosiOS', url: 'https://github.com/hiperema95-ctrl/KronosiOS', status: 'cached'});
        return;
      }
      const data = (await upstream.json()) as {
        full_name?: string;
        stargazers_count?: number;
        updated_at?: string;
        html_url?: string;
      };
      res.json({
        repo: data.full_name ?? 'hiperema95-ctrl/KronosiOS',
        stars: data.stargazers_count ?? 0,
        updatedAt: data.updated_at ?? null,
        url: data.html_url ?? 'https://github.com/hiperema95-ctrl/KronosiOS',
        status: 'live',
      });
    } catch {
      res.json({
        repo: 'hiperema95-ctrl/KronosiOS',
        url: 'https://github.com/hiperema95-ctrl/KronosiOS',
        status: 'cached',
      });
    }
  });

  if (process.env.NODE_ENV !== 'production') {
    const vite = await createViteServer({
      server: {middlewareMode: true},
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve(__dirname, 'dist');
    app.use(express.static(distPath));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distPath, 'index.html'));
    });
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`Sonic iOS Mod Manager in ascolto su http://localhost:${PORT}`);
  });
}

startServer();
