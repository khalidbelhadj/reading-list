import { useMutation } from "@tanstack/react-query";
import { useCallback } from "react";

import { logout } from "../../logout/actions";
import { submitOAuthDecision } from "./actions";
import { ConsentCard } from "./consent-card";

export const ConsentFlow = ({
  authorizationId,
  clientName,
  accountEmail,
}: {
  authorizationId: string;
  clientName: string;
  accountEmail?: string;
}) => {
  const decisionMutation = useMutation({
    mutationFn: (decision: "approve" | "deny") =>
      submitOAuthDecision({ decision, authorizationId }),
    onSuccess: ({ redirectUrl }) => {
      // The redirect target is the MCP client's callback, a full page
      // navigation out of the app.
      window.location.assign(redirectUrl);
    },
  });

  const switchAccountMutation = useMutation({
    mutationFn: () => logout("local"),
    onSuccess: () => {
      const back = `/oauth/consent?authorization_id=${encodeURIComponent(authorizationId)}`;
      window.location.assign(`/login?redirect=${encodeURIComponent(back)}`);
    },
  });

  const handleAllow = useCallback(
    () => decisionMutation.mutate("approve"),
    [decisionMutation],
  );
  const handleCancel = useCallback(
    () => decisionMutation.mutate("deny"),
    [decisionMutation],
  );
  const handleSwitchAccount = useCallback(
    () => switchAccountMutation.mutate(),
    [switchAccountMutation],
  );

  return (
    <ConsentCard
      clientName={clientName}
      accountEmail={accountEmail}
      busy={decisionMutation.isPending || decisionMutation.isSuccess}
      errorMessage={
        decisionMutation.isError
          ? "Something went wrong. Try again."
          : undefined
      }
      onAllow={handleAllow}
      onCancel={handleCancel}
      onSwitchAccount={handleSwitchAccount}
    />
  );
};
