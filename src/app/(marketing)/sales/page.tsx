import type { Metadata } from 'next';
import Link from 'next/link';
import { staticSeoPage } from '@/config/seo-pages';
import { pageMetadata } from '@/lib/seo-defaults';
import { getSeoOverride, withSeo } from '@/lib/seo';
import { ClockIcon, TagIcon } from '@/components/icons/icons';
import { PageSeo } from '@/components/seo/page-seo';

const PAGE = staticSeoPage('/sales');

export async function generateMetadata(): Promise<Metadata> {
  return withSeo(PAGE.path, pageMetadata(PAGE));
}

export default async function SalesPage() {
  const seo = await getSeoOverride(PAGE.path);

  return (
    <div className="relative overflow-hidden">
      <div aria-hidden="true" className="pointer-events-none absolute inset-0 -z-10">
        <div className="absolute left-1/2 top-0 h-[28rem] w-[56rem] -translate-x-1/2 rounded-full bg-brand/10 blur-[120px]" />
      </div>

      <div className="mx-auto max-w-3xl px-4 py-14">
        <PageSeo seo={PAGE} />
        <span className="inline-flex items-center gap-1.5 rounded-pill bg-brand-soft px-3 py-1.5 text-xs font-bold uppercase tracking-wide text-brand-strong">
          <TagIcon className="h-3.5 w-3.5" />
          Sales
        </span>
        <h1 className="mt-3 text-4xl font-black tracking-tight text-content sm:text-5xl">
          {seo?.h1 ? seo.h1 : <>Peptide <span className="italic text-brand">sales.</span></>}
        </h1>
        <p className="mt-5 text-base leading-relaxed text-muted sm:text-lg">
          Supplier sales and limited-time discounts, compared on cost per mg so a headline
          percentage off is checked against the price you actually pay.
        </p>

        <section aria-labelledby="sales-coming-soon" className="mt-10">
          <div className="flex flex-col items-center rounded-card border border-dashed border-line bg-surface-raised px-6 py-14 text-center">
            <span
              aria-hidden="true"
              className="flex h-14 w-14 items-center justify-center rounded-pill bg-brand-soft text-brand-strong"
            >
              <ClockIcon className="h-7 w-7" />
            </span>
            <h2 id="sales-coming-soon" className="mt-5 text-2xl font-black text-content">
              Coming soon
            </h2>
            <p className="mt-3 max-w-md text-sm leading-relaxed text-muted">
              We are still verifying which supplier sales are real discounts rather than a raised
              list price. This page stays empty until there is something accurate to show.
            </p>
            <div className="mt-7 flex flex-wrap items-center justify-center gap-3">
              <Link
                href="/coupon"
                className="inline-flex items-center gap-1.5 rounded-pill bg-brand px-5 py-2.5 text-sm font-bold text-surface transition-colors duration-150 hover:bg-brand-strong"
              >
                Browse coupon codes
              </Link>
              <Link
                href="/"
                className="inline-flex items-center gap-1.5 rounded-pill border border-line bg-surface px-5 py-2.5 text-sm font-bold text-content transition-colors duration-150 hover:border-brand"
              >
                Compare prices
              </Link>
            </div>
          </div>
        </section>
      </div>
    </div>
  );
}
