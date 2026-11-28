import { useState } from "react";
import { Link, Navigate, useNavigate } from "react-router-dom";
import { useMutation } from "@tanstack/react-query";
import { Eye, EyeOff } from "lucide-react";
import toast from "react-hot-toast";
import { login as loginRequest } from "../services/authService";
import { validateLogin } from "../utils/validateLogin";
import { useAuthStore } from "../store/authStore";

const LoginPage = () => {
  const navigate = useNavigate();
  const token = useAuthStore((state) => state.token);
  const setSession = useAuthStore((state) => state.setSession);
  const [form, setForm] = useState({ email: "", password: "" });
  const [errors, setErrors] = useState({});
  const [showPassword, setShowPassword] = useState(false);

  const login = useMutation({
    mutationFn: loginRequest,
    onSuccess: (session) => {
      setSession(session);
      toast.success(`Selamat datang, ${session.user.name}.`);
      navigate("/", { replace: true });
    },
    onError: (error) =>
      toast.error(error.response?.data?.error?.message ?? error.message),
  });

  const handleChange = (event) => {
    const { name, value } = event.target;
    setForm((prev) => ({ ...prev, [name]: value }));
    setErrors((prev) => ({ ...prev, [name]: undefined }));
  };

  const handleSubmit = (event) => {
    event.preventDefault();
    const nextErrors = validateLogin(form);
    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) return;

    login.mutate({ email: form.email.trim(), password: form.password });
  };

  if (token) return <Navigate to="/" replace />;

  return (
    <main className="flex min-h-screen items-center justify-center bg-base-300 p-4">
      <section className="w-full max-w-sm rounded-box bg-base-100 p-6 shadow-[var(--kk-shadow-card)]">
        <header className="mb-6 flex flex-col items-center gap-2 text-center">
          <img src="/logo.png" alt="" className="size-11" />
          <div>
            <h1 className="font-display text-2xl font-bold text-base-content">
              KopiKita
            </h1>
            <p className="text-sm font-semibold text-base-content/70">
              Dashboard Barista &amp; Admin
            </p>
          </div>
        </header>

        <form noValidate onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label htmlFor="email" className="mb-1 block text-sm font-semibold">
              Email
            </label>
            <input
              id="email"
              name="email"
              type="email"
              autoComplete="username"
              placeholder="johndoe@gmail.com"
              className="input input-lg w-full"
              value={form.email}
              onChange={handleChange}
              aria-invalid={Boolean(errors.email)}
              aria-describedby={errors.email ? "email-error" : undefined}
            />
            {errors.email && (
              <p
                id="email-error"
                role="alert"
                className="mt-1 text-xs font-semibold text-error"
              >
                {errors.email}
              </p>
            )}
          </div>

          <div>
            <label
              htmlFor="password"
              className="mb-1 block text-sm font-semibold"
            >
              Kata sandi
            </label>
            <div className="relative">
              <input
                id="password"
                name="password"
                type={showPassword ? "text" : "password"}
                autoComplete="current-password"
                placeholder="••••••••"
                className="input input-lg w-full pr-14"
                value={form.password}
                onChange={handleChange}
                aria-invalid={Boolean(errors.password)}
                aria-describedby={errors.password ? "password-error" : undefined}
              />
              <button
                type="button"
                onClick={() => setShowPassword((value) => !value)}
                aria-label={
                  showPassword
                    ? "Sembunyikan kata sandi"
                    : "Tampilkan kata sandi"
                }
                aria-pressed={showPassword}
                className="btn btn-ghost btn-circle absolute top-1/2 right-1 -translate-y-1/2"
              >
                {showPassword ? (
                  <EyeOff aria-hidden="true" size={18} />
                ) : (
                  <Eye aria-hidden="true" size={18} />
                )}
              </button>
            </div>
            {errors.password && (
              <p
                id="password-error"
                role="alert"
                className="mt-1 text-xs font-semibold text-error"
              >
                {errors.password}
              </p>
            )}
          </div>

          <div className="flex justify-end">
            <Link
              to="/lupa-password"
              className="link link-hover text-sm font-semibold text-secondary"
            >
              Lupa password?
            </Link>
          </div>

          <button
            type="submit"
            className="btn btn-primary btn-lg w-full"
            disabled={login.isPending}
            aria-busy={login.isPending}
          >
            {login.isPending ? "Memproses…" : "Masuk"}
          </button>
        </form>
      </section>
    </main>
  );
};

export default LoginPage;
