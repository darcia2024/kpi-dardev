import assert from "node:assert/strict";
import test from "node:test";
import { readdir } from "node:fs/promises";
import { createHostedDatabase, hostedFixture as f, loginHostedFixture } from "./fixtures/hosted-database";
import { parseHostedAccess } from "../src/platform/authorization/hosted-access";
import { scopeText } from "../src/lib/scope-text";

test("the access context names the divisions of the account's organization only", async () => {
  const names = (await readdir(new URL("../supabase/migrations/", import.meta.url))).filter(n => /^2026100200(0[3-9]|1[0-9]|2[0-3])00|^2026100300|^20261005003100|^20261006003[23]00|^20261[12]/.test(n)).sort();
  const db = await createHostedDatabase(names.map(n => `migrations/${n}`), ["WORKSPACE_READ"]);
  try {
    await db.exec(`insert into org.divisions(organization_id,code,name) values('${f.organization}','IOD','Intelijen & Operasional');
     insert into org.organizations(code,name) values('LAIN','Organisasi lain');
     insert into org.divisions(organization_id,code,name) select id,'RAHASIA_LAIN','Divisi organisasi lain' from org.organizations where code='LAIN';`);
    await loginHostedFixture(db, f.owner);
    const raw = (await db.query<{ v: unknown }>("select public.kpi_access_context() v")).rows[0].v;
    const access = parseHostedAccess(raw, f.owner, "one@example.org");
    assert.ok(access, "context still parses");
    assert.deepEqual(access.divisions, [{ organizationCode: "KPI", code: "IOD", name: "Intelijen & Operasional" }]);
    assert.equal(scopeText({ organizationCode: "KPI_PPMI_MESIR", periodCode: "2026_2027", divisionCode: "IOD" }, undefined, [{ organizationCode: "KPI_PPMI_MESIR", code: "IOD", name: "Intelijen & Operasional" }]), "Periode 2026–2027 · Intelijen & Operasional");
    await loginHostedFixture(db, f.stranger);
    const stranger = (await db.query<{ v: { divisions?: unknown[] } | null }>("select public.kpi_access_context() v")).rows[0].v;
    assert.ok(!stranger?.divisions?.length, "an account without assignment or grant sees no division list");
  } finally { await db.close(); }
});
