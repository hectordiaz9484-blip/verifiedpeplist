import type { MetadataRoute } from 'next';
import { site } from '@/config/site';
import { getIndexDecisions } from '@/lib/seo';
import { listSitePages } from '@/lib/seo/site-pages';

const ORIGIN = `https://${site.domain}`;

/**
 * Generated from the pages that exist right now, filtered to the ones that are
 * actually indexable by the rules in src/lib/seo/indexing.ts.
 *
 * Listing a noindex URL asks a crawler to fetch a page that then tells it to go
 * away, so the filter is the point of the file, not an optimisation. While the
 * site-wide setting keeps only "/" in search, that is all this returns; it grows
 * on its own as pages become indexable.
 *
 * No `lastModified`: the per-page change dates are not tracked, and a generated
 * "now" on every page would tell search engines the whole site changed at every
 * deploy.
 */
export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const pages = await listSitePages();
  const decisions = await getIndexDecisions(pages.map((page) => page.path));

  return pages
    .filter((page) => decisions.get(page.path)?.indexable ?? false)
    .map((page) => ({ url: new URL(page.path, ORIGIN).toString() }));
}
