import test from "node:test";
import assert from "node:assert/strict";
import { parseLoginResponse } from "./session.js";

const admin = { token: "mock_sanctum_token_admin", user: { role: "admin" } };

test("menerima sesi admin", () => {
  assert.deepEqual(parseLoginResponse(admin), admin);
});

test("menerima sesi barista", () => {
  const barista = { token: "t", user: { role: "barista" } };
  assert.deepEqual(parseLoginResponse(barista), barista);
});

test("menolak akun customer", () => {
  assert.throws(
    () => parseLoginResponse({ token: "t", user: { role: "customer" } }),
    /pelanggan/,
  );
});

test("menolak respons tanpa token", () => {
  assert.throws(() => parseLoginResponse({ user: { role: "admin" } }), /tidak valid/);
});
