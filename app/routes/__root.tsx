// Side-effect import (not ?url): in dev Vite owns the stylesheet through the
// module graph; in prod the build collects it into the route CSS assets.
import "../globals.css";

import type { QueryClient } from "@tanstack/react-query";
import {
  createRootRouteWithContext,
  HeadContent,
  Outlet,
  Scripts,
} from "@tanstack/react-router";
import type React from "react";

import { NotFound } from "@/components/not-found";
import { RouteError } from "@/components/route-error";

// The pages follow the system appearance; the apps own the theme setting.
const THEME_SCRIPT = `(function(){try{if(matchMedia("(prefers-color-scheme:dark)").matches)document.documentElement.classList.add("dark")}catch(e){}})()`;

const RootDocument = ({ children }: { children: React.ReactNode }) => (
  <html lang="en" suppressHydrationWarning>
    <head>
      <HeadContent />
    </head>
    <body className="bg-background font-sans text-foreground">
      {children}
      <Scripts />
    </body>
  </html>
);

export const Route = createRootRouteWithContext<{ queryClient: QueryClient }>()(
  {
    head: () => ({
      meta: [
        { charSet: "utf-8" },
        { name: "viewport", content: "width=device-width, initial-scale=1" },
        { title: "Reading List" },
      ],
      links: [{ rel: "icon", href: "/favicon.svg", type: "image/svg+xml" }],
      scripts: [{ children: THEME_SCRIPT }],
    }),
    shellComponent: RootDocument,
    component: Outlet,
    errorComponent: RouteError,
    notFoundComponent: NotFound,
  },
);
