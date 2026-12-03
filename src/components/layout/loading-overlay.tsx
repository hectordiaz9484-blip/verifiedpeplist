'use client';

import { useEffect, useRef, useState } from 'react';
import { LogoMark } from '@/components/layout/logo-mark';

/**
 * Appears only after this long, so a navigation that resolves quickly never
 * flashes an overlay at the reader.
 */
const SHOW_AFTER_MS = 150;
/** How long 100% stays on screen before the overlay clears. */
const SETTLE_MS = 220;
const TICK_MS = 90;
/**
 * A browser cannot report how much of a server-rendered route has arrived, so
 * the bar eases towards this ceiling and only reaches 100% when the navigation
 * actually completes. It never claims to be finished before it is.
 */
const CEILING = 92;

function nextPercent(current: number): number {
  const remaining = CEILING - current;
  if (remaining <= 0) return CEILING;
  // Decelerating: fast at first, slower the closer it gets to the ceiling.
  return Math.min(CEILING, current + Math.max(0.6, remaining * 0.16));
}

export function LoadingOverlay({ active }: { active: boolean }) {
  const [visible, setVisible] = useState(false);
  const [percent, setPercent] = useState(0);
  const settleTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    if (settleTimer.current) {
      clearTimeout(settleTimer.current);
      settleTimer.current = null;
    }

    if (active) {
      setPercent(0);
      const show = setTimeout(() => setVisible(true), SHOW_AFTER_MS);
      return () => clearTimeout(show);
    }

    if (!visible) return;

    // Finish honestly at 100 before clearing, rather than cutting away mid-bar.
    setPercent(100);
    settleTimer.current = setTimeout(() => {
      setVisible(false);
      setPercent(0);
    }, SETTLE_MS);

    return () => {
      if (settleTimer.current) clearTimeout(settleTimer.current);
    };
    // `visible` is read here but must not restart the effect: only a change of
    // `active` starts or finishes a load.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [active]);

  useEffect(() => {
    if (!visible || !active) return;
    const tick = setInterval(() => setPercent(nextPercent), TICK_MS);
    return () => clearInterval(tick);
  }, [visible, active]);

  if (!visible) return null;

  const rounded = Math.round(percent);

  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed inset-0 z-[100] flex flex-col items-center justify-center gap-6 bg-surface/90 backdrop-blur-sm"
    >
      <LogoMark size={44} className="h-9 w-auto animate-pulse sm:h-11" />

      <div className="flex w-56 flex-col gap-2.5">
        <div className="h-1.5 w-full overflow-hidden rounded-pill bg-surface-sunken">
          <div
            className="h-full rounded-pill bg-brand transition-[width] duration-200 ease-out"
            style={{ width: `${rounded}%` }}
          />
        </div>
        <p className="text-center font-mono text-xs font-bold tabular-nums text-muted">{rounded}%</p>
      </div>

      <span className="sr-only">Loading, {rounded}% complete</span>
    </div>
  );
}
