import { Link } from "@tanstack/react-router";

import { Notice } from "@/components/notice";
import { Button } from "@/components/system/button";

export const NotFound = () => (
  <Notice
    title="Page not found"
    description="There is nothing at this address."
    action={
      <Button variant="ghost" nativeButton={false} render={<Link to="/" />}>
        Go home
      </Button>
    }
  />
);
