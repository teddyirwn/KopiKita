// FE-03: peta aksi terkunci (BR-02) & pembatalan (BR-01) — diuji tanpa DOM.
import assert from "node:assert/strict";
import test from "node:test";
import { NEXT_ACTION, canCancel } from "./orderSelectors.js";

test("BR-02: setiap status aktif hanya satu langkah maju yang sah", () => {
  assert.deepEqual(
    Object.fromEntries(
      Object.entries(NEXT_ACTION).map(([from, action]) => [from, action.to]),
    ),
    {
      MENUNGGU: "DIPROSES",
      DIPROSES: "SIAP_DIAMBIL",
      SIAP_DIAMBIL: "SELESAI",
    },
  );
});

test("BR-02: status final tidak punya aksi maju maupun pembatalan", () => {
  for (const status of ["SELESAI", "DIBATALKAN"]) {
    assert.equal(NEXT_ACTION[status], undefined);
    assert.equal(canCancel(status), false);
  }
});

test("BR-01: pembatalan hanya diizinkan saat MENUNGGU", () => {
  assert.equal(canCancel("MENUNGGU"), true);
  for (const status of ["DIPROSES", "SIAP_DIAMBIL"]) {
    assert.equal(canCancel(status), false);
  }
});
