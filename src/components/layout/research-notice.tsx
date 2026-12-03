import Link from 'next/link';
import { RESEARCH_USE_NOTICE } from '@/config/site';
import { WarningIcon } from '@/components/icons/icons';

export function ResearchNotice() {
  return (
    // Neutral rather than green-tinted: this is a legal notice, so it should
    // read as quiet page chrome instead of borrowing the brand colour, which
    // on a green-tinted band made it look like a promotion.
    <div className="border-y border-line bg-surface-sunken">
      <p className="mx-auto flex max-w-shell flex-wrap items-center justify-center gap-x-3 gap-y-1.5 px-4 py-3.5 text-center text-sm text-muted">
        <WarningIcon className="hidden h-4 w-4 shrink-0 text-coupon sm:block" />
        <span>
          <strong className="font-mono text-xs font-bold uppercase tracking-[0.08em] text-content">
            Research Use Only.
          </strong>{' '}
          {RESEARCH_USE_NOTICE.replace('Research Use Only. ', '')}
        </span>
        <Link
          href="/disclaimer"
          className="font-bold text-brand underline decoration-line-strong underline-offset-4 transition-colors hover:decoration-brand"
        >
          View full disclaimers →
        </Link>
      </p>
    </div>
  );
}
