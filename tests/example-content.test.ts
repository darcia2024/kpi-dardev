import assert from "node:assert/strict";
import test from "node:test";
import { isExampleContent } from "../src/platform/content/example-content";

test("example content from the CONTOH seed stays off the public site", () => {
  for (const title of ["CONTOH · Mengenal peran KPI dalam menjaga interaksi Masisir", "SAMPLE · What KPI does for Indonesian students in Egypt", "Ahmad Fauzan (CONTOH)", "Ketua (CONTOH)"]) assert.equal(isExampleContent(title), true, title);
  for (const title of ["Contoh adab bertamu di asrama", "Mengenal peran KPI", "Sample size in the 2026 survey", "Laporan kegiatan CONTOH-nya belum ada"]) assert.equal(isExampleContent(title), false, title);
});
