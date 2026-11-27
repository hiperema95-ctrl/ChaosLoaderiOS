type SA1SoundType = 'move' | 'confirm' | 'back' | 'save' | 'error';

export const BGM_TRACK_URL = '/assets/aistudio/Lo-fi_Instrumental_-_usesuno.com_afb3f54a.mp3';

class SA1AudioEngine {
  private ctx: AudioContext | null = null;
  private bgm: HTMLAudioElement | null = null;
  private muted = false;
  private unlockBound = false;

  setMuted(muted: boolean) {
    this.muted = muted;
    if (this.bgm) {
      if (muted) {
        this.bgm.pause();
      } else {
        this.bgm.play().catch(() => {});
      }
    }
  }

  isMuted(): boolean {
    return this.muted;
  }

  /** Initializes looping Lo-fi background music and starts automatically on the first user interaction. */
  initBackgroundMusic() {
    if (typeof window === 'undefined' || typeof Audio === 'undefined') return;
    if (!this.bgm) {
      const audio = new Audio(BGM_TRACK_URL);
      audio.loop = true;
      audio.volume = 0.35;
      audio.preload = 'auto';
      this.bgm = audio;
    }

    if (!this.muted && this.bgm.paused) {
      this.bgm.play().catch(() => {
        // Browser autoplay blocked until first gesture; bind one-shot unlock listeners
        this.bindFirstGestureUnlock();
      });
    }
  }

  private bindFirstGestureUnlock() {
    if (this.unlockBound || typeof window === 'undefined') return;
    this.unlockBound = true;

    const unlock = () => {
      if (!this.muted && this.bgm && this.bgm.paused) {
        this.bgm.play().catch(() => {});
      }
      window.removeEventListener('pointerdown', unlock);
      window.removeEventListener('keydown', unlock);
      this.unlockBound = false;
    };

    window.addEventListener('pointerdown', unlock, {once: true, passive: true});
    window.addEventListener('keydown', unlock, {once: true, passive: true});
  }

  private getContext(): AudioContext | null {
    if (this.muted || typeof window === 'undefined') return null;
    const AudioCtx =
      window.AudioContext || (window as unknown as {webkitAudioContext?: typeof AudioContext}).webkitAudioContext;
    if (!AudioCtx) return null;
    if (!this.ctx) {
      try {
        this.ctx = new AudioCtx();
      } catch {
        return null;
      }
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  play(type: SA1SoundType) {
    // Save sound intentionally removed per user preference
    if (type === 'save') return;

    const ctx = this.getContext();
    if (!ctx) return;

    const now = ctx.currentTime;
    const gain = ctx.createGain();
    gain.connect(ctx.destination);

    if (type === 'move') {
      const osc = ctx.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(660, now);
      osc.frequency.exponentialRampToValueAtTime(980, now + 0.045);
      gain.gain.setValueAtTime(0.04, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.055);
      osc.connect(gain);
      osc.start(now);
      osc.stop(now + 0.06);
      return;
    }

    if (type === 'confirm') {
      [784, 1174.66].forEach((freq, idx) => {
        const osc = ctx.createOscillator();
        const g = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, now + idx * 0.055);
        g.gain.setValueAtTime(0.05, now + idx * 0.055);
        g.gain.exponentialRampToValueAtTime(0.001, now + idx * 0.055 + 0.14);
        osc.connect(g);
        g.connect(ctx.destination);
        osc.start(now + idx * 0.055);
        osc.stop(now + idx * 0.055 + 0.15);
      });
      return;
    }

    if (type === 'back') {
      const osc = ctx.createOscillator();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(520, now);
      osc.frequency.exponentialRampToValueAtTime(280, now + 0.09);
      gain.gain.setValueAtTime(0.04, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.1);
      osc.connect(gain);
      osc.start(now);
      osc.stop(now + 0.11);
      return;
    }

    if (type === 'error') {
      const osc = ctx.createOscillator();
      osc.type = 'sawtooth';
      osc.frequency.setValueAtTime(210, now);
      osc.frequency.linearRampToValueAtTime(155, now + 0.14);
      gain.gain.setValueAtTime(0.04, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.15);
      osc.connect(gain);
      osc.start(now);
      osc.stop(now + 0.16);
    }
  }
}

export const sa1Audio = new SA1AudioEngine();
