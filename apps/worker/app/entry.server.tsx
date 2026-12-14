import { Effect } from "effect";
import { renderToReadableStream } from "react-dom/server";
import {
  type AppLoadContext,
  type EntryContext,
  type HandleErrorFunction,
  ServerRouter,
  isRouteErrorResponse,
} from "react-router";

export default function handleRequest(
  request: Request,
  responseStatusCode: number,
  responseHeaders: Headers,
  routerContext: EntryContext,
  _loadContext: AppLoadContext,
): Promise<Response> {
  let statusCode = responseStatusCode;

  return renderToReadableStream(<ServerRouter context={routerContext} url={request.url} />, {
    signal: request.signal,
    onError() {
      statusCode = 500;
    },
  }).then((stream) => {
    responseHeaders.set("Content-Type", "text/html; charset=utf-8");

    return new Response(stream, {
      headers: responseHeaders,
      status: statusCode,
    });
  });
}

export const handleError: HandleErrorFunction = (error, { request }) => {
  if (request.signal.aborted) {
    return;
  }

  if (isRouteErrorResponse(error) && error.status === 404) {
    return;
  }

  Effect.runSync(
    Effect.logError("React Router request error").pipe(
      Effect.annotateLogs({ pathname: new URL(request.url).pathname }),
    ),
  );
};
