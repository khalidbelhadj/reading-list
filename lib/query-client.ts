import { QueryClient } from "@tanstack/react-query";

// One QueryClient per browser session (the router creates a fresh one per
// SSR request via getRouter). The pages here only run a mutation or two.
export const makeQueryClient = () => new QueryClient();
