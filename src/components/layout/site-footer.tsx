import Link from 'next/link';
import { footerNav, site, whatsappUrl } from '@/config/site';
import { LogoMark } from '@/components/layout/logo-mark';

export function SiteFooter() {
  const year = new Date().getUTCFullYear();

  return (
    <footer
      // Full-bleed on the page ground rather than a floating panel: the footer
      // closes the page, so a hairline rule is enough to separate it and the
      // canvas carries straight through from the last section.
      className="mt-16 border-t border-line bg-surface-raised"
    >
      <div className="mx-auto max-w-shell px-4 py-16">
        <div className="flex flex-wrap items-start justify-between gap-6 border-b border-line pb-10">
          <h2 className="max-w-xl text-[clamp(2.25rem,6vw,4rem)] leading-[0.95] text-content">
            Compare before you <span className="text-brand">buy.</span>
          </h2>
          <a
            href={`mailto:${site.contactEmail}`}
            className="btn-pill inline-flex items-center px-5 py-3 text-sm"
          >
            {site.contactEmail}
          </a>
        </div>

        {/* Two link columns on phones: stacked one-per-row, the five groups
            alone ran well over a screen and a half. */}
        <div className="grid grid-cols-2 gap-x-6 gap-y-10 pt-10 md:grid-cols-3 lg:grid-cols-6">
          <div className="col-span-2 md:col-span-3 lg:col-span-2">
            <span className="flex items-center gap-2 text-xl font-black tracking-tight">
              <LogoMark size={44} />
            </span>
            <p className="mt-4 max-w-sm text-base leading-relaxed text-muted">{site.tagline}</p>
            <a
              href={`mailto:${site.contactEmail}`}
              className="mt-4 block break-all font-mono text-base text-content underline decoration-line-strong underline-offset-4 transition-colors hover:text-brand hover:decoration-brand"
            >
              {site.contactEmail}
            </a>
            <a
              href={whatsappUrl}
              target="_blank"
              rel="nofollow noopener noreferrer"
              className="mt-2 block text-base text-content underline decoration-line-strong underline-offset-4 transition-colors hover:text-brand hover:decoration-brand"
            >
              WhatsApp {site.whatsapp}
            </a>
          </div>

          {footerNav.map((group) => (
            <nav key={group.heading} aria-labelledby={`footer-${group.heading}`}>
              <h2
                id={`footer-${group.heading}`}
                className="eyebrow flex items-center gap-2"
              >
                <span aria-hidden="true" className="h-1 w-1 rounded-full bg-accent" />
                {group.heading}
              </h2>
              <ul className="mt-4 space-y-2">
                {group.links.map((link) => (
                  <li key={link.href + link.label}>
                    <Link
                      href={link.href}
                      className="block py-0.5 text-base text-content underline decoration-line-strong underline-offset-4 transition-colors hover:text-brand hover:decoration-brand"
                    >
                      {link.label}
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>
          ))}
        </div>

        <div className="mt-10 flex flex-wrap items-center justify-between gap-2 border-t border-line pt-6">
          <span className="eyebrow">
            © {year} {site.name}. All rights reserved.
          </span>
        </div>
      </div>
    </footer>
  );
}
