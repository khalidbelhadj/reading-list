import { useEffect } from "react";

import { Notice } from "@/components/notice";
import { Button } from "@/components/system/button";

// Router-level error boundary (the root route's errorComponent).
export const RouteError = ({
  error,
  reset,
}: {
  // The router types a thrown value as unknown: anything can be thrown.
  error: unknown;
  reset: () => void;
}) => {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <Notice
      title="Something went wrong"
      description={error instanceof Error ? error.message : String(error)}
      action={
        <Button variant="primary" onClick={reset}>
          Try again
        </Button>
      }
    />
  );
};
