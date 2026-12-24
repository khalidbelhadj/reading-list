# Sourced by the production build scripts: the version, and the hosted Supabase
# project and web server, from server/.env.prod (never printed) or, on the
# release runner, from the environment. Release builds only: a development
# build never points at production.
#
# Every commit on main has its own version: the first two numbers are in
# project.yml, the third is the count of commits, which is also the build
# number the Mac app compares to tell whether an update is newer.
[[ $(git rev-parse --is-shallow-repository) == false ]] || { print -u2 "prod: a shallow clone has no version; fetch the whole history"; exit 1; }
RELEASE_BUILD=$(git rev-list --count HEAD)
RELEASE_VERSION="$(sed -n 's/^ *MARKETING_VERSION: "\(.*\)"$/\1/p' project.yml).$RELEASE_BUILD"
[[ $RELEASE_VERSION == <->.<->.<-> ]] || { print -u2 "prod: no MARKETING_VERSION like \"1.0\" in project.yml"; exit 1; }
envfile="$(git rev-parse --show-toplevel)/server/.env.prod"
[[ -f $envfile ]] || envfile="$(git rev-parse --path-format=absolute --git-common-dir)/../server/.env.prod"
[[ -f $envfile || -n ${RL_SUPABASE_URL:-} ]] || { print -u2 "prod: no .env.prod"; exit 1; }
prodValue() { grep -E "^$1=" "$envfile" | head -1 | cut -d= -f2- | sed -e 's/^"//' -e 's/"$//'; }
PROD_SETTINGS=(
  RL_SUPABASE_URL="${RL_SUPABASE_URL:-$(prodValue NEXT_PUBLIC_SUPABASE_URL)}"
  RL_SUPABASE_ANON_KEY="${RL_SUPABASE_ANON_KEY:-$(prodValue NEXT_PUBLIC_SUPABASE_ANON_KEY)}"
  RL_API_BASE="${RL_API_BASE:-https://reading-list.khalidbelhadj.com}"
  RL_URL_SCHEME=readinglist-app
  RL_UPDATE_FEED="${RL_UPDATE_FEED-https://api.github.com/repos/khalidbelhadj/reading-list/releases/latest}"
  MARKETING_VERSION=$RELEASE_VERSION
  CURRENT_PROJECT_VERSION=$RELEASE_BUILD
)
[[ -n ${PROD_SETTINGS[1]#*=} && -n ${PROD_SETTINGS[2]#*=} ]] || { print -u2 "prod: .env.prod lacks the Supabase url or key"; exit 1; }
