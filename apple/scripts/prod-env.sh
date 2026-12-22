# Sourced by the production build scripts: the hosted Supabase project and
# web server, from server/.env.prod (never printed). Release builds only:
# a development build never points at production.
envfile="$(git rev-parse --show-toplevel)/server/.env.prod"
[[ -f $envfile ]] || envfile="$(git rev-parse --path-format=absolute --git-common-dir)/../server/.env.prod"
[[ -f $envfile ]] || { print -u2 "prod: no .env.prod"; exit 1; }
prodValue() { grep -E "^$1=" "$envfile" | head -1 | cut -d= -f2- | sed -e 's/^"//' -e 's/"$//'; }
PROD_SETTINGS=(
  RL_SUPABASE_URL="$(prodValue NEXT_PUBLIC_SUPABASE_URL)"
  RL_SUPABASE_ANON_KEY="$(prodValue NEXT_PUBLIC_SUPABASE_ANON_KEY)"
  RL_API_BASE="${RL_API_BASE:-https://reading-list.khalidbelhadj.com}"
  RL_URL_SCHEME=readinglist-app
)
[[ -n ${PROD_SETTINGS[1]#*=} && -n ${PROD_SETTINGS[2]#*=} ]] || { print -u2 "prod: .env.prod lacks the Supabase url or key"; exit 1; }
