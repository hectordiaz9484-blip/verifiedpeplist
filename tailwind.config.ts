import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        // Semantic tokens only. Values live in globals.css so light/dark swap
        // in one place rather than via per-element `dark:` variants.
        surface: 'rgb(var(--surface) / <alpha-value>)',
        'surface-raised': 'rgb(var(--surface-raised) / <alpha-value>)',
        'surface-sunken': 'rgb(var(--surface-sunken) / <alpha-value>)',
        'surface-dark': 'rgb(var(--surface-dark) / <alpha-value>)',
        'surface-dark-2': 'rgb(var(--surface-dark-2) / <alpha-value>)',
        line: 'rgb(var(--line) / <alpha-value>)',
        'line-strong': 'rgb(var(--line-strong) / <alpha-value>)',
        dot: 'rgb(var(--dot) / <alpha-value>)',
        content: 'rgb(var(--content) / <alpha-value>)',
        muted: 'rgb(var(--muted) / <alpha-value>)',
        faint: 'rgb(var(--faint) / <alpha-value>)',
        'on-dark': 'rgb(var(--on-dark) / <alpha-value>)',
        'on-dark-2': 'rgb(var(--on-dark-2) / <alpha-value>)',

        brand: 'rgb(var(--brand) / <alpha-value>)',
        'brand-strong': 'rgb(var(--brand-strong) / <alpha-value>)',
        // The vivid pill-CTA green. Pair only with `text-brand-ink`, never
        // white: white on this green is ~1.9:1 and fails contrast.
        'brand-bright': 'rgb(var(--brand-bright) / <alpha-value>)',
        'brand-ink': 'rgb(var(--brand-ink) / <alpha-value>)',
        'brand-soft': 'rgb(var(--brand-soft) / <alpha-value>)',
        'brand-tint': 'rgb(var(--brand-tint) / <alpha-value>)',

        accent: 'rgb(var(--accent) / <alpha-value>)',
        'accent-strong': 'rgb(var(--accent-strong) / <alpha-value>)',
        'accent-soft': 'rgb(var(--accent-soft) / <alpha-value>)',
        'accent-tint': 'rgb(var(--accent-tint) / <alpha-value>)',

        'cat-1': 'rgb(var(--cat-1) / <alpha-value>)',
        'cat-2': 'rgb(var(--cat-2) / <alpha-value>)',
        'cat-3': 'rgb(var(--cat-3) / <alpha-value>)',
        'cat-4': 'rgb(var(--cat-4) / <alpha-value>)',
        'cat-5': 'rgb(var(--cat-5) / <alpha-value>)',

        promo: 'rgb(var(--promo) / <alpha-value>)',
        'promo-soft': 'rgb(var(--promo-soft) / <alpha-value>)',
        'promo-tint': 'rgb(var(--promo-tint) / <alpha-value>)',

        coupon: 'rgb(var(--coupon) / <alpha-value>)',
        'coupon-soft': 'rgb(var(--coupon-soft) / <alpha-value>)',
        'coupon-tint': 'rgb(var(--coupon-tint) / <alpha-value>)',
        'coupon-ink': 'rgb(var(--coupon-ink) / <alpha-value>)',

        rating: 'rgb(var(--rating) / <alpha-value>)',
        'lab-soft': 'rgb(var(--lab-soft) / <alpha-value>)',
        'lab-ink': 'rgb(var(--lab-ink) / <alpha-value>)',

        ok: 'rgb(var(--ok) / <alpha-value>)',
        warn: 'rgb(var(--warn) / <alpha-value>)',
        danger: 'rgb(var(--danger) / <alpha-value>)',
        info: 'rgb(var(--info) / <alpha-value>)',
        focus: 'rgb(var(--focus) / <alpha-value>)',

        // Grade/tier scale: `bg-tier-a-bg text-tier-a-ink` is the readable
        // pairing, with `tier-a` itself for borders and solid marks.
        'tier-a': 'rgb(var(--tier-a) / <alpha-value>)',
        'tier-a-bg': 'rgb(var(--tier-a-bg) / <alpha-value>)',
        'tier-a-ink': 'rgb(var(--tier-a-ink) / <alpha-value>)',
        'tier-b': 'rgb(var(--tier-b) / <alpha-value>)',
        'tier-b-bg': 'rgb(var(--tier-b-bg) / <alpha-value>)',
        'tier-b-ink': 'rgb(var(--tier-b-ink) / <alpha-value>)',
        'tier-c': 'rgb(var(--tier-c) / <alpha-value>)',
        'tier-c-bg': 'rgb(var(--tier-c-bg) / <alpha-value>)',
        'tier-c-ink': 'rgb(var(--tier-c-ink) / <alpha-value>)',
        'tier-d': 'rgb(var(--tier-d) / <alpha-value>)',
        'tier-d-bg': 'rgb(var(--tier-d-bg) / <alpha-value>)',
        'tier-d-ink': 'rgb(var(--tier-d-ink) / <alpha-value>)',
        'tier-f': 'rgb(var(--tier-f) / <alpha-value>)',
        'tier-f-bg': 'rgb(var(--tier-f-bg) / <alpha-value>)',
        'tier-f-ink': 'rgb(var(--tier-f-ink) / <alpha-value>)',

        // One-off literal colour requested for the footer border, fixed in both
        // themes, unlike the semantic `line` token above.
        'footer-border': '#90908D',
      },
      // A deliberately tight scale with only three real values: 18px for big
      // containers, 10px for interactive elements, and a full pill for hero
      // CTAs. Nothing else — arbitrary radii are what make a design look
      // templated rather than drawn.
      borderRadius: { card: '24px', panel: '24px', pill: '9999px', chip: '14px', box: '24px', bar: '14px' },
      // Exact-pixel gutters requested for the newsletter panel and the boxed footer,
      // kept as tokens (rather than arbitrary `[100px]` values) so they stay reusable.
      // '30' is '100' cut by 70%, for the footer's margin after it read as too wide.
      // 'vial' is the square the compound pages show their vial artwork in.
      spacing: { '30': '30px', '100': '100px', vial: '336px' },
      fontFamily: {
        sans: ['var(--font-body)', '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'Roboto', 'Helvetica Neue', 'Arial', 'sans-serif'],
        display: ['var(--font-display)', '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'Roboto', 'Helvetica Neue', 'Arial', 'sans-serif'],
        mono: ['var(--font-mono)', 'SFMono-Regular', 'ui-monospace', 'Menlo', 'Monaco', 'Consolas', 'Liberation Mono', 'Courier New', 'monospace'],
        icon: ['FontAwesome', 'dashicons', 'sans-serif'],
      },
      fontSize: {
        // For the mini watchlist-count badge, smaller than `micro`, so it still fits the h-4 pill.
        nano: ['0.5625rem', { lineHeight: '0.75rem', letterSpacing: '0.02em' }],
        micro: ['0.6875rem', { lineHeight: '1rem', letterSpacing: '0.06em' }],
        // Exact 130px requested for the "PEPLOOKUP" loading-screen wordmark on laptop-size
        // screens and up; smaller breakpoints use the ordinary type scale instead.
        splash: ['130px', { lineHeight: '1', letterSpacing: '-0.02em' }],
      },
      maxWidth: { shell: '80rem' },
      // Mobile menu panel: viewport minus the sticky header and a bottom gap,
      // so the last link is never hidden behind the browser's toolbar.
      maxHeight: { menu: 'calc(100dvh - 6rem)' },
      // Restrained by design. The heavy negative spread pulls the blur inward
      // so a card reads as seated on the page rather than floating above it;
      // the hairline border, not the shadow, is what defines the edge.
      boxShadow: {
        card: '0 1px 1px rgb(0 0 0 / 0.04), 0 10px 30px -18px rgb(0 0 0 / 0.25)',
        lift: '0 2px 4px rgb(0 0 0 / 0.06), 0 16px 40px -20px rgb(0 0 0 / 0.31)',
        panel: '0 2px 6px -2px rgb(0 0 0 / 0.05), 0 40px 70px -30px rgb(0 0 0 / 0.3)',
      },
    },
  },
  plugins: [],
};

export default config;
