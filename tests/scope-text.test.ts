import assert from "node:assert/strict";
import test from "node:test";
import { scopeText } from "../src/lib/scope-text";

test("assignment labels show words, not database codes", () => {
  assert.equal(scopeText({ organizationCode: "KPI_PPMI_MESIR", periodCode: "2026_2027", divisionCode: null }, "Semua divisi"), "Periode 2026–2027 · Semua divisi");
  assert.equal(scopeText({ organizationCode: "KPI_PPMI_MESIR", periodCode: "CONTOH", divisionCode: "CONTOH_IOD" }), "Periode contoh · Divisi IOD (contoh)");
  assert.equal(scopeText({ organizationCode: "KPI_PPMI_MESIR", periodCode: "2026_2027" }), "Periode 2026–2027");
  assert.equal(scopeText({ organizationCode: "PPMI_MESIR", periodCode: "2026_2027", divisionCode: "RISET_ANALISIS" }), "PPMI MESIR · Periode 2026–2027 · Divisi RISET ANALISIS", "another organization keeps its name");
});
