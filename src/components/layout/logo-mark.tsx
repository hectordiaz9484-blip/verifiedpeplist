import Image from 'next/image';
import { site } from '@/config/site';

export function LogoMark({ size = 32, className }: { size?: number; className?: string }) {
  return (
    <Image
      src="/logo-wordmark.png"
      alt={`${site.name} logo`}
      // logo-wordmark.png is 1600x574, so the width is derived from `size`
      // (the rendered height) rather than hard-coded. A wrong ratio here is
      // what makes next/image letterbox or stretch the mark.
      width={Math.round(size * 2.7875)}
      height={size}
      className={className}
      priority
    />
  );
}
