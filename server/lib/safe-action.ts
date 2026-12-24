import { UnauthorizedError } from "@/lib/auth";
import { type Item } from "@/lib/types";

export class ActionError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ActionError";
  }
}

/** What the request names is not there (any more): the API answers 404. */
export class NotFoundError extends ActionError {
  constructor(message: string) {
    super(message);
    this.name = "NotFoundError";
  }
}

/**
 * A notes write based on an older version of the item. Carries the item as
 * it is now, so the client can merge and retry; the API answers 409 with it.
 */
export class ItemConflictError extends ActionError {
  constructor(readonly item: Item) {
    super("conflict");
    this.name = "ItemConflictError";
  }
}

export const safeAction = <Args extends unknown[], R>(
  fn: (...args: Args) => Promise<R>,
  errorMessage: string = "Something went wrong. Please try again.",
): ((...args: Args) => Promise<R>) => {
  return async (...args: Args) => {
    try {
      return await fn(...args);
    } catch (error) {
      if (error instanceof ActionError || error instanceof UnauthorizedError) {
        throw error;
      }
      console.error("[action]", fn.name || "anonymous", error);
      throw new ActionError(errorMessage);
    }
  };
};
