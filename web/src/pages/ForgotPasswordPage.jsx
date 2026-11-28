import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { ArrowLeft } from "lucide-react";
import toast from "react-hot-toast";
import { forgotPassword, resetPassword } from "../services/authService";
import {
  errorMessage,
  fieldErrors,
  firstError,
  isValidationError,
  retryAfterSeconds,
} from "../utils/apiError";

const OTP_MESSAGE = {
  OTP_INVALID: "Kode OTP salah. Periksa kembali kode pada email Anda.",
  OTP_EXPIRED: "Kode OTP sudah kedaluwarsa. Minta kode baru.",
  OTP_ATTEMPTS_EXCEEDED:
    "Terlalu banyak percobaan salah. Minta kode OTP baru.",
};

// Hanya OTP mati/hangus yang menghentikan percobaan; OTP_INVALID masih bisa dicoba lagi.
const DEAD_OTP = new Set(["OTP_EXPIRED", "OTP_ATTEMPTS_EXCEEDED"]);

const clock = (total) =>
  `${String(Math.floor(total / 60)).padStart(2, "0")}:${String(total % 60).padStart(2, "0")}`;

// FR-W11 / BR-09: reset password staf via OTP email, dua langkah di satu halaman.
const ForgotPasswordPage = () => {
  const navigate = useNavigate();
  const [step, setStep] = useState(1);
  const [email, setEmail] = useState("");
  const [form, setForm] = useState({
    otp: "",
    password: "",
    password_confirmation: "",
  });
  const [errors, setErrors] = useState({});
  const [pending, setPending] = useState(false);
  // expires: masa berlaku OTP, resend: jeda kirim ulang, retry: blokir 429.
  const [countdown, setCountdown] = useState({ expires: 0, resend: 0, retry: 0 });

  // Hitung mundur jalan di kedua langkah agar blokir 429 di langkah 1 ikut habis.
  useEffect(() => {
    const id = setInterval(() => {
      setCountdown((prev) => {
        if (prev.expires === 0 && prev.resend === 0 && prev.retry === 0)
          return prev;
        return {
          expires: Math.max(0, prev.expires - 1),
          resend: Math.max(0, prev.resend - 1),
          retry: Math.max(0, prev.retry - 1),
        };
      });
    }, 1000);
    return () => clearInterval(id);
  }, []);

  const setField = (key) => (event) => {
    setForm((prev) => ({ ...prev, [key]: event.target.value }));
    setErrors((prev) => ({ ...prev, [key]: undefined }));
  };

  const handleRequestOtp = async (event) => {
    event.preventDefault();
    setPending(true);
    setErrors({});
    try {
      const { expiresIn, resendAfter } = await forgotPassword(email.trim());
      // Anti-enumerasi: pesan & perpindahan langkah sama untuk email apa pun.
      toast.success("Jika email terdaftar, kode OTP telah dikirim.");
      setStep(2);
      setCountdown({ expires: expiresIn, resend: resendAfter, retry: 0 });
    } catch (error) {
      if (isValidationError(error)) setErrors(fieldErrors(error));
      else if (error.response?.status === 429)
        setCountdown((prev) => ({
          ...prev,
          retry: retryAfterSeconds(error),
        }));
      toast.error(errorMessage(error, "Gagal mengirim kode OTP."));
    } finally {
      setPending(false);
    }
  };

  const handleResend = async () => {
    setPending(true);
    setErrors({});
    try {
      const { expiresIn, resendAfter } = await forgotPassword(email.trim());
      toast.success("Kode OTP baru telah dikirim.");
      // Kirim ulang tidak mengosongkan field OTP & password (FR-W11).
      setCountdown((prev) => ({
        ...prev,
        expires: expiresIn,
        resend: resendAfter,
      }));
    } catch (error) {
      if (error.response?.status === 429) {
        const retry = retryAfterSeconds(error);
        setCountdown((prev) => ({ ...prev, retry }));
        toast.error(`Terlalu banyak percobaan. Coba lagi dalam ${retry} detik.`);
      } else {
        toast.error(errorMessage(error, "Gagal mengirim ulang kode OTP."));
      }
    } finally {
      setPending(false);
    }
  };

  const handleReset = async (event) => {
    event.preventDefault();
    setPending(true);
    setErrors({});
    try {
      await resetPassword({
        email: email.trim(),
        otp: form.otp.trim(),
        password: form.password,
        password_confirmation: form.password_confirmation,
      });
      toast.success("Kata sandi berhasil diperbarui. Silakan masuk.");
      navigate("/login", { replace: true });
    } catch (error) {
      const code = error.response?.data?.error?.code;
      const remaining =
        error.response?.data?.error?.details?.remaining_attempts;

      if (code === "OTP_INVALID") {
        setErrors({
          otp: [
            remaining
              ? `Kode OTP salah. Sisa ${remaining} percobaan.`
              : OTP_MESSAGE.OTP_INVALID,
          ],
        });
      } else if (DEAD_OTP.has(code)) {
        setErrors({ otp: [OTP_MESSAGE[code]] });
        // OTP hangus/kedaluwarsa: aktifkan kirim ulang di layar yang sama.
        setCountdown((prev) => ({ ...prev, expires: 0, resend: 0 }));
      } else if (isValidationError(error)) {
        const fields = fieldErrors(error);
        setErrors(fields);
        if (fields.email) toast.error(firstError(fields.email));
      } else if (error.response?.status === 429) {
        const retry = retryAfterSeconds(error);
        setCountdown((prev) => ({ ...prev, retry }));
        toast.error(`Terlalu banyak percobaan. Coba lagi dalam ${retry} detik.`);
      } else {
        toast.error(errorMessage(error, "Gagal memperbarui kata sandi."));
      }
    } finally {
      setPending(false);
    }
  };

  const blocked = countdown.retry > 0;
  const expired = step === 2 && countdown.expires === 0;

  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-base-300 p-4">
      <Link
        to="/login"
        className="link link-hover mb-4 inline-flex w-full max-w-md items-center justify-center gap-1 text-sm font-semibold text-base-content/70"
      >
        <ArrowLeft aria-hidden="true" size={16} />
        Kembali ke halaman login
      </Link>

      <section className="w-full max-w-md rounded-box bg-base-100 p-6 shadow-[var(--kk-shadow-card)]">
        <h1 className="font-display text-2xl font-bold">Lupa Password</h1>

        {step === 1 ? (
          <>
            <p className="mt-1 text-sm text-base-content/70">
              Masukkan email akun Anda. Kode OTP 6 digit akan dikirim ke
              email tersebut.
            </p>

            <form onSubmit={handleRequestOtp} noValidate className="mt-4 space-y-4">
              <label className="block">
                <span className="mb-1 block text-sm font-semibold">Email</span>
                <input
                  required
                  type="email"
                  maxLength={150}
                  autoComplete="email"
                  placeholder="johndoe@gmail.com"
                  value={email}
                  onChange={(event) => {
                    setEmail(event.target.value);
                    setErrors({});
                  }}
                  className="input input-lg w-full"
                  aria-invalid={Boolean(errors.email)}
                  aria-describedby={errors.email ? "otp-email-error" : undefined}
                />
                {errors.email && (
                  <p
                    id="otp-email-error"
                    role="alert"
                    className="mt-1 text-xs font-semibold text-error"
                  >
                    {firstError(errors.email)}
                  </p>
                )}
              </label>

              <button
                type="submit"
                className="btn btn-primary btn-lg w-full"
                disabled={pending || blocked}
                aria-busy={pending}
              >
                {blocked
                  ? `Coba lagi dalam ${clock(countdown.retry)}`
                  : pending
                    ? "Mengirim…"
                    : "Kirim Kode OTP"}
              </button>
            </form>
          </>
        ) : (
          <>
            <p className="mt-1 text-sm text-base-content/70">
              Kode OTP dikirim ke{" "}
              <strong className="text-base-content">{email}</strong>. Masukkan
              kode beserta kata sandi baru Anda.
            </p>

            <form onSubmit={handleReset} noValidate className="mt-4 space-y-4">
              <label className="block">
                <span className="mb-1 block text-sm font-semibold">
                  Kode OTP (6 digit)
                </span>
                <input
                  required
                  inputMode="numeric"
                  autoComplete="one-time-code"
                  maxLength={6}
                  value={form.otp}
                  onChange={setField("otp")}
                  className="input input-lg w-full font-mono tracking-[0.3em]"
                  aria-invalid={Boolean(errors.otp)}
                  aria-describedby={errors.otp ? "otp-code-error" : undefined}
                />
                {errors.otp && (
                  <p
                    id="otp-code-error"
                    role="alert"
                    className="mt-1 text-xs font-semibold text-error"
                  >
                    {firstError(errors.otp)}
                  </p>
                )}
              </label>

              <label className="block">
                <span className="mb-1 block text-sm font-semibold">
                  Kata sandi baru
                </span>
                <input
                  required
                  type="password"
                  autoComplete="new-password"
                  value={form.password}
                  onChange={setField("password")}
                  className="input input-lg w-full"
                  aria-invalid={Boolean(errors.password)}
                  aria-describedby={
                    errors.password ? "otp-password-error" : undefined
                  }
                />
                {errors.password && (
                  <p
                    id="otp-password-error"
                    role="alert"
                    className="mt-1 text-xs font-semibold text-error"
                  >
                    {firstError(errors.password)}
                  </p>
                )}
              </label>

              <label className="block">
                <span className="mb-1 block text-sm font-semibold">
                  Konfirmasi kata sandi baru
                </span>
                <input
                  required
                  type="password"
                  autoComplete="new-password"
                  value={form.password_confirmation}
                  onChange={setField("password_confirmation")}
                  className="input input-lg w-full"
                  aria-invalid={Boolean(errors.password_confirmation)}
                  aria-describedby={
                    errors.password_confirmation
                      ? "otp-confirm-error"
                      : undefined
                  }
                />
                {errors.password_confirmation && (
                  <p
                    id="otp-confirm-error"
                    role="alert"
                    className="mt-1 text-xs font-semibold text-error"
                  >
                    {firstError(errors.password_confirmation)}
                  </p>
                )}
              </label>

              {expired ? (
                <p role="alert" className="text-xs font-semibold text-error">
                  Kode OTP sudah kedaluwarsa. Silakan minta kode baru.
                </p>
              ) : (
                <p className="text-xs text-base-content/60">
                  Kode berlaku {clock(countdown.expires)} lagi.
                </p>
              )}

              <button
                type="submit"
                className="btn btn-primary btn-lg w-full"
                disabled={pending || blocked || expired}
                aria-busy={pending}
              >
                {blocked
                  ? `Coba lagi dalam ${clock(countdown.retry)}`
                  : pending
                    ? "Menyimpan…"
                    : "Simpan Kata Sandi Baru"}
              </button>

              <div className="flex items-center justify-between gap-2">
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={() => {
                    setStep(1);
                    setErrors({});
                    setForm({ otp: "", password: "", password_confirmation: "" });
                  }}
                  disabled={pending}
                >
                  Ganti email
                </button>
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  onClick={handleResend}
                  disabled={pending || blocked || countdown.resend > 0}
                >
                  {countdown.resend > 0
                    ? `Kirim ulang (${countdown.resend}s)`
                    : "Kirim ulang kode"}
                </button>
              </div>
            </form>
          </>
        )}
      </section>
    </main>
  );
};

export default ForgotPasswordPage;
