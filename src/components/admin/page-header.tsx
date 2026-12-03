import { LogoutButton } from '@/components/admin/logout-button';

export function AdminPageHeader({ title }: { title: string }) {
  return (
    // Plain white rather than a green tint band: the header sits above every
    // admin page, so a coloured strip there tinted the whole product and left
    // nothing for the brand colour to actually mean.
    <header className="flex items-center justify-between gap-3 border-b border-line bg-surface-raised px-4 py-4 sm:gap-4 sm:px-8 sm:py-5">
      <div className="min-w-0 flex-1">
        <p className="eyebrow">Dashboard</p>
        <h1 className="mt-1 truncate text-xl text-content sm:text-2xl">{title}</h1>
      </div>
      <LogoutButton />
    </header>
  );
}
