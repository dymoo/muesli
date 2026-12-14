import { Links, Meta, Outlet, Scripts, ScrollRestoration, isRouteErrorResponse } from "react-router";

import type { Route } from "./+types/root";

import stylesheetUrl from "./app.css?url";

export const links: Route.LinksFunction = () => [{ rel: "stylesheet", href: stylesheetUrl }];

export function Layout({ children }: { readonly children: React.ReactNode }) {
  return (
    <html lang="en" className="dark">
      <head>
        <meta charSet="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <Meta />
        <Links />
      </head>
      <body className="min-h-dvh bg-background text-foreground antialiased">
        {children}
        <ScrollRestoration />
        <Scripts />
      </body>
    </html>
  );
}

export default function Root() {
  return <Outlet />;
}

export function ErrorBoundary({ error }: Route.ErrorBoundaryProps) {
  const heading =
    isRouteErrorResponse(error) && error.status === 404 ? "Page not found" : "Something went wrong";

  const detail = isRouteErrorResponse(error)
    ? error.statusText || "That page isn’t available here."
    : "Your synced notes weren’t changed. Refresh to try again.";

  return (
    <main className="flex min-h-dvh items-center justify-center bg-background px-6 py-12">
      <div className="glass max-w-md rounded-[26px] p-6 text-center">
        <h1 className="type-title-2 mb-2 text-foreground">{heading}</h1>
        <p className="type-subhead text-foreground-2">{detail}</p>
      </div>
    </main>
  );
}
