import { IconBookmarkFilled } from "@tabler/icons-react";
import type React from "react";

import { Button } from "@/components/system/button";
import { TextLink } from "@/components/system/link";
import { Spinner } from "@/components/system/spinner";
import { Surface } from "@/components/system/surface";

type ConsentCardProps = {
  // The MCP client asking for access, as it registered itself.
  clientName: string;
  // The signed-in account the grant would apply to.
  accountEmail?: string;
  busy?: boolean;
  // A failed decision (network, expired mid-click), shown under the buttons.
  errorMessage?: string;
  onAllow: () => void;
  onCancel: () => void;
  onSwitchAccount: () => void;
};

type ConsentNoticeProps = {
  title: string;
  description: string;
  action?: React.ReactNode;
};

const AppMark = () => (
  <div
    aria-hidden
    className="flex size-10 items-center justify-center rounded-surface bg-primary text-primary-foreground shadow-depth-button-primary"
  >
    <IconBookmarkFilled className="size-5" />
  </div>
);

const ConsentFrame = ({ children }: { children: React.ReactNode }) => (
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

/** The one-screen "allow this app to connect" prompt for MCP clients. */
export const ConsentCard = ({
  clientName,
  accountEmail,
  busy = false,
  errorMessage,
  onAllow,
  onCancel,
  onSwitchAccount,
}: ConsentCardProps) => (
  <ConsentFrame>
    <div className="flex flex-col gap-2">
      <h1 className="font-content text-title font-medium text-balance">
        {clientName} wants to connect to your reading list
      </h1>
      <p className="text-body text-muted-foreground">
        Read and edit your items, notes and flashcards.
      </p>
    </div>
    <div className="flex w-full flex-col gap-2">
      <Button variant="primary" size="lg" disabled={busy} onClick={onAllow}>
        {busy ? <Spinner /> : "Allow"}
      </Button>
      <Button variant="ghost" size="lg" disabled={busy} onClick={onCancel}>
        Cancel
      </Button>
      {errorMessage && (
        <p className="text-small text-destructive">{errorMessage}</p>
      )}
    </div>
    {accountEmail && (
      <p className="text-small text-muted-foreground">
        Signed in as {accountEmail}.{" "}
        <TextLink
          variant="quiet"
          className="underline underline-offset-[3px]"
          href="/login"
          onClick={(event) => {
            event.preventDefault();
            onSwitchAccount();
          }}
        >
          Not you?
        </TextLink>
      </p>
    )}
  </ConsentFrame>
);

/** Error and expired states, in the same card as the prompt. */
export const ConsentNotice = ({
  title,
  description,
  action,
}: ConsentNoticeProps) => (
  <ConsentFrame>
    <div className="flex flex-col gap-2">
      <h1 className="font-content text-title font-medium text-balance">
        {title}
      </h1>
      <p className="text-body text-muted-foreground">{description}</p>
    </div>
    {action}
  </ConsentFrame>
);
