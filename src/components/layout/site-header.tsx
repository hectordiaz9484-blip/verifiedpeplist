import Link from 'next/link';
import { primaryNav, site } from '@/config/site';
import { ChevronDownIcon, HeartIcon } from '@/components/icons/icons';
import { MobileNav } from '@/components/layout/mobile-nav';
import { WatchlistCountBadge } from '@/components/layout/watchlist-count-badge';
import { LogoMark } from '@/components/layout/logo-mark';
import { NavLink } from '@/components/layout/nav-link';

function Wordmark() {
  return (
    <Link href="/" className="flex shrink-0 items-center gap-2" aria-label={`${site.name} home`}>
      {/* `size` sets the intrinsic dimensions next/image reserves; the h-*
          classes set what actually renders. Keeping them in step avoids a
          blurry upscale and a layout shift on load. */}
      <LogoMark size={40} className="h-8 w-auto sm:h-10" />
    </Link>
  );
}

export function SiteHeader() {
  return (
    // Full-bleed white bar with a hairline rule, not a floating blurred pill:
    // the reference header reads as part of the page chrome, and the pill's
    // shadow competed with the promo bar sitting directly above it.
    <header className="sticky top-0 z-40 border-b border-line bg-surface-raised">
      {/* py trimmed from 4 to 3.5 as the logo grew 32px -> 40px, so the bar's
          overall height stays where it was instead of growing with the mark. */}
      <div className="relative mx-auto flex w-full max-w-shell items-center gap-2 px-4 py-3.5 sm:gap-4 sm:px-6">
        <Wordmark />

        {/* xl, not lg: the eight uppercase items wrap to two rows and push the
            page wider than the viewport below ~1280px. */}
        <nav aria-label="Primary" className="hidden flex-1 justify-center xl:flex">
          <ul className="flex items-center gap-0.5">
            {primaryNav.map((item) => (
              <li key={item.label} className="group relative">
                <NavLink
                  href={item.href}
                  // Mono uppercase, with the current section marked by a quiet
                  // grey pill. A solid green fill on every hover made the whole
                  // nav flash and left nothing for the CTA to stand out against.
                  className="inline-flex items-center gap-1 rounded-chip px-3.5 py-2 font-mono text-xs font-bold uppercase tracking-[0.08em] text-content transition-colors hover:bg-surface-sunken"
                  activeClassName="bg-surface-sunken"
                >
                  {item.label}
                  {item.children ? (
                    <ChevronDownIcon className="h-3.5 w-3.5 text-faint transition-transform group-hover:rotate-180" />
                  ) : null}
                </NavLink>

                {item.children ? (
                  // Hover-and-focus reveal: focus-within keeps the submenu
                  // reachable by keyboard, not just by pointer.
                  <div className="invisible absolute left-1/2 top-full w-64 -translate-x-1/2 pt-1 opacity-0 transition group-hover:visible group-hover:opacity-100 group-focus-within:visible group-focus-within:opacity-100">
                    <div className="rounded-card border border-line bg-surface-raised p-2 shadow-lift">
                      {item.childrenHeading ? (
                        <p className="px-3 py-1.5 text-micro font-bold uppercase text-faint">
                          {item.childrenHeading}
                        </p>
                      ) : null}
                      <ul>
                        {item.children.map((child) => (
                          <li key={child.href + child.label}>
                            <Link
                              href={child.href}
                              className="group/item block rounded-chip px-3 py-2 transition-colors hover:bg-brand-soft"
                            >
                              <span className="text-sm font-semibold text-content group-hover/item:text-brand-strong">
                                {child.label}
                              </span>
                              {child.hint ? (
                                <span className="block text-xs text-muted">{child.hint}</span>
                              ) : null}
                            </Link>
                          </li>
                        ))}
                      </ul>
                    </div>
                  </div>
                ) : null}
              </li>
            ))}
          </ul>
        </nav>

        <div className="ml-auto flex items-center gap-1 xl:ml-0">
          <Link
            href="/watchlist"
            aria-label="Watchlist"
            className="relative rounded-chip p-2 text-content transition-colors hover:bg-surface-sunken"
          >
            <HeartIcon className="h-5 w-5" />
            <WatchlistCountBadge className="absolute -right-1 -top-1" />
          </Link>
          <MobileNav />
        </div>
      </div>
    </header>
  );
}
