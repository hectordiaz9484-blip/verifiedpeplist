import Link from 'next/link';
import { ArrowRightIcon } from '@/components/icons/icons';

export interface Promotion {
  readonly id: string;
  readonly headline: string;
  readonly detail: string;
  readonly endsAt: string;
  readonly href: string;
}

function remaining(endsAt: string, now: Date): string | null {
  const end = new Date(endsAt).getTime();
  if (Number.isNaN(end)) return null;
  const ms = end - now.getTime();
  if (ms <= 0) return null;
  const hours = Math.floor(ms / 3_600_000);
  return `${Math.floor(hours / 24)}d ${hours % 24}h left`;
}

/**
 * Renders nothing when no promotion is live, rather than showing an empty bar
 * or a countdown that has already expired.
 */
export function PromoBar({ promotion }: { promotion: Promotion | null }) {
  if (!promotion) return null;
  const left = remaining(promotion.endsAt, new Date());
  if (!left) return null;

  return (
    // Flat near-black rather than a green gradient with a dot overlay: the bar
    // sits directly above the white header, so a busy band there competed with
    // the navigation instead of framing it.
    <div className="bg-surface-dark text-white">
      <div className="mx-auto flex max-w-shell flex-wrap items-center justify-center gap-x-4 gap-y-2 px-4 py-3 text-sm">
        <p className="font-display text-base font-extrabold tracking-tight">{promotion.headline}</p>
        <p className="hidden font-mono text-xs uppercase tracking-[0.08em] text-white/60 sm:block">
          {promotion.detail}
        </p>
        <span className="font-mono text-xs uppercase tracking-[0.08em] text-white/50">Ends in</span>
        <span className="rounded-pill bg-white/10 px-3 py-1 font-mono text-xs font-bold tracking-wider">
          {left}
        </span>
        <Link
          href={promotion.href}
          className="inline-flex items-center gap-1.5 rounded-pill bg-brand px-5 py-1.5 text-xs font-bold text-white transition-colors hover:bg-brand-strong"
        >
          Get Deal
          <ArrowRightIcon className="h-3.5 w-3.5" />
        </Link>
      </div>
    </div>
  );
}
