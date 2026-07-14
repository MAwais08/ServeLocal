import { NextFunction, Request, RequestHandler, Response } from 'express';

type AsyncController<Req extends Request> = (req: Req, res: Response) => Promise<void>;

// Express 4 never forwards a rejected promise from an async handler to error
// middleware -- without this, a thrown/rejected error inside a route handler
// just hangs the response until the client times out.
export function asyncHandler<Req extends Request = Request>(
  controller: AsyncController<Req>
): RequestHandler {
  return (req, res, next: NextFunction) => {
    controller(req as Req, res).catch(next);
  };
}
