// @ts-check
import js from "@eslint/js";
import reactPlugin from "eslint-plugin-react";
import reactCompiler from "eslint-plugin-react-compiler";
import reactHooks from "eslint-plugin-react-hooks";
import simpleImportSort from "eslint-plugin-simple-import-sort";
import unusedImports from "eslint-plugin-unused-imports";
import globals from "globals";
import tseslint from "typescript-eslint";

/** @type {import("eslint").Linter.Config[]} */
const config = [
  {
    ignores: [
      // The native apps: Swift, plus Swift package checkouts that ship JS.
      "apple/**",
      "node_modules/",
      "extension/",
      ".claude/",
      "dist/",
      ".output/",
      ".vercel/",
      ".tanstack/",
      ".nitro/",
      "app/routeTree.gen.ts",
    ],
  },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  reactPlugin.configs.flat.recommended,
  reactPlugin.configs.flat["jsx-runtime"],
  ...reactHooks.configs["flat/recommended"],
  {
    languageOptions: {
      globals: { ...globals.browser, ...globals.node },
    },
    settings: {
      react: { version: "detect" },
    },
    plugins: {
      "react-compiler": reactCompiler,
      "simple-import-sort": simpleImportSort,
      "unused-imports": unusedImports,
    },
    rules: {
      // `catch {}` is an established pattern here for best-effort URL probing.
      "no-empty": ["error", { allowEmptyCatch: true }],
      // stripAnsi-style regexes legitimately match the ESC control character.
      "no-control-regex": "off",
      "react-compiler/react-compiler": "error",
      "react-hooks/exhaustive-deps": "error",
      "react/no-unstable-nested-components": ["error", { allowAsProps: true }],
      // React Compiler is enabled and hoists inline arrows on list rows, so
      // jsx-no-bind would only produce noise on hot row callbacks. Leaving
      // it as "warn" was the worst middle ground — relying on the compiler
      // is the intent.
      "react/jsx-no-bind": "off",
      // Covered by TypeScript itself; prop-types are not used in a TS app.
      "react/prop-types": "off",
      "simple-import-sort/imports": "error",
      "simple-import-sort/exports": "error",
      "@typescript-eslint/consistent-type-imports": [
        "error",
        { fixStyle: "inline-type-imports" },
      ],
      "max-lines": [
        "error",
        { max: 500, skipBlankLines: true, skipComments: true },
      ],
      "max-lines-per-function": [
        "error",
        { max: 250, skipBlankLines: true, skipComments: true },
      ],
      complexity: ["error", 25],
      "react/function-component-definition": [
        "error",
        {
          namedComponents: "arrow-function",
          unnamedComponents: "arrow-function",
        },
      ],
      "@typescript-eslint/no-unused-vars": "off",
      "unused-imports/no-unused-imports": "error",
      "unused-imports/no-unused-vars": [
        "warn",
        {
          vars: "all",
          varsIgnorePattern: "^_",
          args: "after-used",
          argsIgnorePattern: "^_",
        },
      ],
    },
  },
  {
    // Page code renders in the browser: never the db or server-only modules.
    files: [
      "components/**/*.{ts,tsx}",
      "app/routes/**/*.tsx",
      "app/*.{ts,tsx}",
    ],
    // app/server.ts IS the server: it's the process entry, never bundled for
    // the client. The rule below exists to keep server code out of the client
    // bundle, which is exactly not the risk here.
    ignores: ["app/server.ts"],
    rules: {
      "@typescript-eslint/no-restricted-imports": [
        "error",
        {
          patterns: [
            {
              group: [
                "@/db",
                "@/db/*",
                "drizzle-orm",
                "drizzle-orm/*",
                "postgres",
              ],
              allowTypeImports: true,
              message: "Server-only. Pages call server functions instead.",
            },
            {
              group: ["**/*.server"],
              allowTypeImports: true,
              message: "Server-only module.",
            },
            {
              // The action impls under app/actions/* don't end in .server.ts;
              // importing one would pull db code into the client bundle with
              // no other lint error.
              group: ["@/app/actions", "@/app/actions/*"],
              allowTypeImports: true,
              message: "Server-only.",
            },
          ],
        },
      ],
    },
  },
  {
    // Scripts, tests, and schema files are exempt from the size budgets —
    // they are not product code.
    files: ["scripts/**", "**/*.test.ts", "db/**"],
    rules: {
      "max-lines": "off",
      "max-lines-per-function": "off",
      complexity: "off",
    },
  },
  {
    // Grandfathered over-complexity — shrink this list, never grow it.
    files: ["lib/url.server.ts"],
    rules: {
      complexity: "off",
    },
  },
];

export default config;
