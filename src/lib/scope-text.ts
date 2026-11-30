import { formatPreviewPeriodLabel } from "@/lib/period-label";

// Access data carries codes only (KPI_PPMI_MESIR, 2026_2027, CONTOH_IOD). These turn them into words for pengurus.
const homeOrganization = "KPI_PPMI_MESIR";

export function organizationName(code: string): string {
  return code === homeOrganization ? "KPI PPMI Mesir" : code.replaceAll("_", " ");
}

export function periodName(code: string): string {
  return code === "CONTOH" ? "Periode contoh" : `Periode ${formatPreviewPeriodLabel(code)}`;
}

export function divisionName(code: string): string {
  const example = code.startsWith("CONTOH_");
  return `Divisi ${(example ? code.slice(7) : code).replaceAll("_", " ")}${example ? " (contoh)" : ""}`;
}

// KPI has one organization, so its name is left out unless a scope belongs to another one.
export function scopeText(scope: { organizationCode: string; periodCode: string; divisionCode?: string | null }, wholeLabel?: string): string {
  return [
    scope.organizationCode === homeOrganization ? null : organizationName(scope.organizationCode),
    periodName(scope.periodCode),
    scope.divisionCode ? divisionName(scope.divisionCode) : wholeLabel ?? null
  ].filter(Boolean).join(" · ");
}
