import { Link } from "@tanstack/react-router";

import { Notice } from "@/pages/notice";
import { Button } from "@/pages/ui/button";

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
