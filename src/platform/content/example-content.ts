// The CONTOH seed (supabase/manual/contoh-isi.sql) marks every example title this way. The portal keeps
// showing it for practice; the public site leaves it out. Matching is case-sensitive so a real title
// such as "Contoh adab bertamu" stays visible.
export function isExampleContent(title: string): boolean {
  return /^(CONTOH|SAMPLE) ·/.test(title) || /\((CONTOH|SAMPLE)\)/.test(title);
}
