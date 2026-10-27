import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        teal: { DEFAULT: "#0097A7", dark: "#007C89" },
        ink: "#0B1F26",
        muted: "#6B7C85",
        line: "#E3EAEC",
        canvas: "#F4F7F8",
        night: "#0A1219",
      },
      fontFamily: {
        display: ["var(--font-sora)", "sans-serif"],
        sans: ["var(--font-manrope)", "sans-serif"],
      },
      boxShadow: { card: "0 2px 16px rgba(8, 44, 52, 0.05)" },
    },
  },
  plugins: [],
};
export default config;
