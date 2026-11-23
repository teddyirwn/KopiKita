import test from "node:test";
import assert from "node:assert/strict";
import { validateLogin } from "./validateLogin.js";

test("menolak form kosong", () => {
  assert.deepEqual(Object.keys(validateLogin({ email: "", password: "" })), [
    "email",
    "password",
  ]);
});

test("menerima email dan kata sandi valid", () => {
  assert.deepEqual(
    validateLogin({ email: "admin@kopikita.test", password: "password" }),
    {},
  );
});

test("menolak format email salah", () => {
  assert.ok(validateLogin({ email: "admin", password: "password" }).email);
});
