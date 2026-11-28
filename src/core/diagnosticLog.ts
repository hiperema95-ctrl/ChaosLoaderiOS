export interface DiagnosticLogEntry {
  timestamp: string;
  category: string;
  message: string;
}

const LOG_STORAGE_KEY = 'chaosloaderios_web_diagnostic_log_v1';
const MAX_STORED_LINES = 400;

export function formatDiagnosticLine(category: string, message: string, date: Date = new Date()): string {
  const pad2 = (n: number) => String(n).padStart(2, '0');
  const pad3 = (n: number) => String(n).padStart(3, '0');
  const ts =
    `${date.getFullYear()}-${pad2(date.getMonth() + 1)}-${pad2(date.getDate())} ` +
    `${pad2(date.getHours())}:${pad2(date.getMinutes())}:${pad2(date.getSeconds())}.${pad3(date.getMilliseconds())}`;
  const clean = message.replace(/\r?\n/g, ' | ');
  return `[${ts}] [WEB] [${category}] ${clean}`;
}

export function trimDiagnosticLines(lines: string[], maxLines: number = MAX_STORED_LINES): string[] {
  if (lines.length <= maxLines) return lines;
  return ['[... older log lines trimmed ...]', ...lines.slice(lines.length - (maxLines - 1))];
}

class WebDiagnosticLogger {
  private lines: string[] = [];
  private listeners: Set<() => void> = new Set();

  constructor() {
    this.loadFromStorage();
    if (this.lines.length === 0) {
      this.log('SESSION', 'ChaosLoaderiOS v1.0.0 Web diagnostic log initialized');
    }
  }

  private loadFromStorage(): void {
    if (typeof window === 'undefined') return;
    try {
      const raw = window.localStorage.getItem(LOG_STORAGE_KEY);
      if (!raw) return;
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) {
        this.lines = parsed.filter((x): x is string => typeof x === 'string');
      }
    } catch {
      // Ignore storage read issues
    }
  }

  private saveToStorage(): void {
    if (typeof window === 'undefined') return;
    try {
      window.localStorage.setItem(LOG_STORAGE_KEY, JSON.stringify(this.lines));
    } catch {
      // Ignore storage write issues
    }
  }

  log(category: string, message: string): void {
    const line = formatDiagnosticLine(category, message);
    this.lines = trimDiagnosticLines([...this.lines, line], MAX_STORED_LINES);
    this.saveToStorage();
    for (const cb of this.listeners) cb();
  }

  getText(): string {
    return this.lines.join('\n');
  }

  getLineCount(): number {
    return this.lines.length;
  }

  clear(): void {
    this.lines = [formatDiagnosticLine('LOG', 'Log cleared by user')];
    this.saveToStorage();
    for (const cb of this.listeners) cb();
  }

  subscribe(listener: () => void): () => void {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  }
}

export const webDiagnosticLog = new WebDiagnosticLogger();
