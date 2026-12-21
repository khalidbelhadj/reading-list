import { NoticeFrame } from "@/components/notice";
import { Button } from "@/components/system/button";
import { TextLink } from "@/components/system/link";
import { Spinner } from "@/components/system/spinner";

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
  <NoticeFrame>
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
  </NoticeFrame>
);
