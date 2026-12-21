import { IconBookmarkFilled } from "@tabler/icons-react";
import type React from "react";

import { Surface } from "@/components/system/surface";

const AppMark = () => (
  <div
    aria-hidden
    className="flex size-10 items-center justify-center rounded-surface bg-primary text-primary-foreground shadow-depth-button-primary"
  >
    <IconBookmarkFilled className="size-5" />
  </div>
);

/** The one card every page of this server is: the mark, then its content. */
export const NoticeFrame = ({ children }: { children: React.ReactNode }) => (
  <div className="flex min-h-dvh items-center justify-center px-5">
    <Surface
      padding="lg"
      className="flex w-full max-w-sm flex-col items-center gap-6 text-center"
    >
      <AppMark />
      {children}
    </Surface>
  </div>
);

/** A title, a line under it, and an optional action, in the frame. */
export const Notice = ({
  title,
  description,
  action,
}: {
  title: string;
  description: React.ReactNode;
  action?: React.ReactNode;
}) => (
  <NoticeFrame>
    <div className="flex flex-col gap-2">
      <h1 className="font-content text-title font-medium text-balance">
        {title}
      </h1>
      <p className="text-body text-muted-foreground">{description}</p>
    </div>
    {action}
  </NoticeFrame>
);
