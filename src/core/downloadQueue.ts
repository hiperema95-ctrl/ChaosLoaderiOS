export type QueueItemStatus = 'downloading' | 'extracting' | 'queued' | 'paused' | 'completed' | 'failed';

export interface DownloadQueueEntry {
  id: string;
  modId: number;
  modName: string;
  filename: string;
  downloadUrl?: string;
  filesize: number;
  status: QueueItemStatus;
  phase: string;
  progress: number; // 0.0 ... 1.0
  loadedBytes: number;
  totalBytes: number;
  bytesPerSecond: number;
  message?: string;
  // Optional metadata for resuming/starting queued Web items
  modPayload?: unknown;
}

export interface AggregateDownloadMetrics {
  averageProgress: number; // 0.0 ... 1.0
  averagePercent: number; // 0 ... 100
  activeCount: number; // downloading + extracting + queued + paused
  totalBatchCount: number; // non-failed items in queue
  completedCount: number;
  downloadingCount: number;
  queuedCount: number;
  pausedCount: number;
  totalBytesPerSecond: number;
  loadedBytes: number;
  totalBytes: number;
  primaryModName: string;
  primaryFilename: string;
  primaryPhase: string;
  isAllPaused: boolean;
  isAllFinished: boolean;
  hasError: boolean;
}

export function clampProgress(value: number): number {
  if (!Number.isFinite(value)) return 0;
  return Math.max(0, Math.min(1, value));
}

export function enqueueDownloadItem(
  queue: DownloadQueueEntry[],
  newItem: Omit<DownloadQueueEntry, 'status' | 'progress' | 'loadedBytes' | 'bytesPerSecond'> & {
    status?: QueueItemStatus;
  },
): {queue: DownloadQueueEntry[]; added: boolean; duplicateId?: string} {
  // Prevent duplicating the same mod + filename if already active, queued, or paused
  const existing = queue.find(
    (item) =>
      item.modId === newItem.modId &&
      item.filename === newItem.filename &&
      (item.status === 'downloading' ||
        item.status === 'extracting' ||
        item.status === 'queued' ||
        item.status === 'paused'),
  );
  if (existing) {
    return {queue, added: false, duplicateId: existing.id};
  }

  // If every existing item in the queue is already finished/failed, start a clean batch
  const hasLiveItems = queue.some(
    (item) =>
      item.status === 'downloading' ||
      item.status === 'extracting' ||
      item.status === 'queued' ||
      item.status === 'paused',
  );
  const baseQueue = hasLiveItems ? queue : [];

  const entry: DownloadQueueEntry = {
    ...newItem,
    status: newItem.status ?? 'queued',
    progress: 0,
    loadedBytes: 0,
    totalBytes: Math.max(0, newItem.totalBytes || newItem.filesize || 0),
    bytesPerSecond: 0,
  };

  return {queue: [...baseQueue, entry], added: true};
}

export function selectNextQueuedId(queue: DownloadQueueEntry[]): string | null {
  const hasActive = queue.some((item) => item.status === 'downloading' || item.status === 'extracting');
  if (hasActive) return null;
  const next = queue.find((item) => item.status === 'queued');
  return next ? next.id : null;
}

export function markItemPaused(
  queue: DownloadQueueEntry[],
  id: string,
  pausedPhaseLabel: string,
): DownloadQueueEntry[] {
  return queue.map((item) => {
    if (item.id !== id) return item;
    if (item.status !== 'downloading' && item.status !== 'queued') return item;
    return {
      ...item,
      status: 'paused',
      phase: pausedPhaseLabel,
      bytesPerSecond: 0,
      message: undefined,
    };
  });
}

export function prioritizeAndResumeItem(
  queue: DownloadQueueEntry[],
  targetId: string,
  pausedPhaseLabel: string,
  queuedPhaseLabel: string,
): {queue: DownloadQueueEntry[]; pausedPreviousId: string | null} {
  let pausedPreviousId: string | null = null;
  const target = queue.find((item) => item.id === targetId);
  if (!target || (target.status !== 'queued' && target.status !== 'paused' && target.status !== 'failed')) {
    return {queue, pausedPreviousId: null};
  }

  const updated = queue.map((item) => {
    if (item.id === targetId) {
      return {
        ...item,
        status: 'queued' as const,
        phase: queuedPhaseLabel,
        message: undefined,
      };
    }
    if (item.status === 'downloading') {
      pausedPreviousId = item.id;
      return {
        ...item,
        status: 'paused' as const,
        phase: pausedPhaseLabel,
        bytesPerSecond: 0,
      };
    }
    return item;
  });

  // Move target item right to the front of non-completed items so selectNextQueuedId picks it immediately
  const promoted = updated.find((i) => i.id === targetId)!;
  const rest = updated.filter((i) => i.id !== targetId);
  return {queue: [promoted, ...rest], pausedPreviousId};
}

export function removeDownloadItem(queue: DownloadQueueEntry[], id: string): DownloadQueueEntry[] {
  return queue.filter((item) => item.id !== id);
}

export function clearFinishedDownloadItems(queue: DownloadQueueEntry[]): DownloadQueueEntry[] {
  return queue.filter((item) => item.status !== 'completed' && item.status !== 'failed');
}

export function computeAggregateDownloadMetrics(queue: DownloadQueueEntry[]): AggregateDownloadMetrics | null {
  if (queue.length === 0) return null;

  const nonFailed = queue.filter((item) => item.status !== 'failed');
  const failed = queue.filter((item) => item.status === 'failed');

  if (nonFailed.length === 0) {
    const firstErr = failed[0];
    return {
      averageProgress: 0,
      averagePercent: 0,
      activeCount: 0,
      totalBatchCount: failed.length,
      completedCount: 0,
      downloadingCount: 0,
      queuedCount: 0,
      pausedCount: 0,
      totalBytesPerSecond: 0,
      loadedBytes: 0,
      totalBytes: firstErr.totalBytes,
      primaryModName: firstErr.modName,
      primaryFilename: firstErr.filename,
      primaryPhase: firstErr.phase,
      isAllPaused: false,
      isAllFinished: true,
      hasError: true,
    };
  }

  const downloading = nonFailed.filter((i) => i.status === 'downloading' || i.status === 'extracting');
  const queued = nonFailed.filter((i) => i.status === 'queued');
  const paused = nonFailed.filter((i) => i.status === 'paused');
  const completed = nonFailed.filter((i) => i.status === 'completed');

  const activeCount = downloading.length + queued.length + paused.length;
  const sumProgress = nonFailed.reduce(
    (acc, item) => acc + (item.status === 'completed' ? 1 : clampProgress(item.progress)),
    0,
  );
  const averageProgress = clampProgress(sumProgress / nonFailed.length);
  const averagePercent = Math.max(0, Math.min(100, Math.round(averageProgress * 100)));

  const totalBytesPerSecond = downloading.reduce((acc, i) => acc + Math.max(0, i.bytesPerSecond || 0), 0);
  const loadedBytes = nonFailed.reduce((acc, i) => acc + Math.max(0, i.loadedBytes || 0), 0);
  const totalBytes = nonFailed.reduce((acc, i) => acc + Math.max(0, i.totalBytes || 0), 0);

  const primary = downloading[0] ?? paused[0] ?? queued[0] ?? completed[completed.length - 1] ?? nonFailed[0];
  const isAllFinished = activeCount === 0;
  const isAllPaused = activeCount > 0 && downloading.length === 0 && queued.length === 0 && paused.length > 0;

  return {
    averageProgress,
    averagePercent,
    activeCount,
    totalBatchCount: nonFailed.length,
    completedCount: completed.length,
    downloadingCount: downloading.length,
    queuedCount: queued.length,
    pausedCount: paused.length,
    totalBytesPerSecond,
    loadedBytes,
    totalBytes,
    primaryModName: primary.modName,
    primaryFilename: primary.filename,
    primaryPhase: primary.phase,
    isAllPaused,
    isAllFinished,
    hasError: false,
  };
}
