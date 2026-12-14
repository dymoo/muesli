import { act, cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { Predicate } from "effect";
import { afterEach, describe, expect, it } from "vitest";

import { MuesliDashboard } from "../../app/components/dashboard/MuesliDashboard.tsx";

const originalFetch = globalThis.fetch;

afterEach(() => {
  cleanup();
  globalThis.fetch = originalFetch;
  window.history.replaceState(null, "", "/");
});

function installStubFetch(handler: (pathname: string, authHeader: string | null) => Response) {
  globalThis.fetch = (input, init) => {
    const rawUrl = Predicate.isString(input) ? input : input instanceof URL ? input.href : input.url;
    const pathname = new URL(rawUrl, "http://127.0.0.1").pathname;
    const headers = new Headers(init?.headers);

    return Promise.resolve(handler(pathname, headers.get("Authorization")));
  };
}

describe("MuesliDashboard", () => {
  it("unlocks with a valid token, renders meeting notes and transcript, and locks again", () => {
    installStubFetch((pathname, authHeader) => {
      if (authHeader !== "Bearer synthetic-token-0123456789abcdef0123") {
        return new Response("{}", { status: 401 });
      }

      if (pathname === "/meetings") {
        return Response.json([{ meeting: "atlas-1", body: "Atlas launch review" }]);
      }

      if (pathname === "/detail") {
        return Response.json([
          { id: "title", body: "Atlas launch review", revision: 1 },
          { id: "state", body: "Recording", revision: 2 },
          { id: "notes", body: "Open the beta on Monday.", revision: 3 },
          { id: "summary", body: "Beta opens Monday for 50 teams.", revision: 4 },
          { id: "turn-1", body: "00:08:02  Maya\nWe have fifty teams on the waitlist.", revision: 5 },
        ]);
      }

      return Response.json(null);
    });

    render(<MuesliDashboard mode="cloud" />);

    const input = screen.getByLabelText("Access token");

    fireEvent.change(input, {
      target: { value: "synthetic-token-0123456789abcdef0123" },
    });
    fireEvent.click(screen.getByRole("button", { name: "Open Library" }));

    return waitFor(() => {
      expect(screen.getByRole("heading", { name: "Atlas launch review" })).toBeTruthy();
      expect(screen.getByText("Open the beta on Monday.")).toBeTruthy();
      expect(screen.getByText("Live")).toBeTruthy();
    }).then(() => {
      fireEvent.click(screen.getByRole("button", { name: "Lock Library" }));

      expect(screen.getByLabelText("Access token")).toBeTruthy();

      return null;
    });
  });

  it("auto-unlocks from the local loopback hash token and scrubs the URL hash", () => {
    window.history.replaceState(null, "", "/#ephemeral-local-token");

    installStubFetch((pathname, authHeader) => {
      if (authHeader !== "Bearer ephemeral-local-token") {
        return new Response("{}", { status: 401 });
      }

      if (pathname === "/meetings") {
        return Response.json([{ meeting: "demo-1", body: "Local synthetic meeting" }]);
      }

      if (pathname === "/detail") {
        return Response.json([
          { id: "title", body: "Local synthetic meeting", revision: 1 },
          { id: "notes", body: "Offline local notes.", revision: 2 },
        ]);
      }

      return Response.json(null);
    });

    render(<MuesliDashboard mode="local" />);

    return waitFor(() => {
      expect(screen.getByRole("heading", { name: "Local synthetic meeting" })).toBeTruthy();
      expect(screen.getByText("Local Mac")).toBeTruthy();
      expect(window.location.hash).toBe("");
    });
  });
  it("ignores a pending response after locking the library", () => {
    const pending = Promise.withResolvers<Response>();
    globalThis.fetch = () => pending.promise;
    render(<MuesliDashboard mode="cloud" initialToken="fixture" />);
    fireEvent.click(screen.getByRole("button", { name: "Lock Library" }));

    return Promise.resolve(
      act(() => {
        pending.resolve(Response.json([]));

        return pending.promise.then(() => undefined);
      }),
    ).then(() => {
      expect(screen.getByLabelText("Access token")).toBeTruthy();

      return null;
    });
  });

  it("reloads snapshots when a meeting is reopened", () => {
    let imageRequests = 0;
    installStubFetch((path) => {
      if (path === "/meetings")
        return Response.json([
          { meeting: "atlas", body: "Atlas" },
          { meeting: "demo", body: "Demo" },
        ]);

      if (path === "/image") {
        imageRequests += 1;

        return Response.json({ jpeg: "YWJj" });
      }

      return Response.json([{ id: "shot-1", body: "00:01:00  Browser\nSample", revision: 1 }]);
    });
    render(<MuesliDashboard mode="cloud" initialToken="fixture" />);

    return waitFor(() => expect(imageRequests).toBe(1))
      .then(() => {
        fireEvent.click(screen.getByText("Demo"));

        return waitFor(() => expect(imageRequests).toBe(2));
      })
      .then(() => {
        fireEvent.click(screen.getByText("Atlas"));

        return waitFor(() => expect(imageRequests).toBe(3));
      });
  });
});
