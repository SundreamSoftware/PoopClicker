#!/usr/bin/env bash
# Run in Cloud Shell after OAuth client creation. No secret in shell history or repo.
set -euo pipefail
set +x
project=poopclicker
client=98121133899-ilgn02qsv3udfvffob16jreadi473vam.apps.googleusercontent.com
secret=pc-pgs-oauth
gc() { gcloud "$@" --project="$project" --quiet; }
gc services enable secretmanager.googleapis.com
if ! gc secrets describe "$secret" >/dev/null 2>&1; then
  gc secrets create "$secret" --replication-policy=automatic
fi
read -r -s -p 'PoopClicker Game Server client secret: ' value
echo
[[ -n "$value" ]] || exit 1
version=$(printf %s "$value" | gc secrets versions add "$secret" --data-file=- --format='value(name)')
unset value
version=${version##*/}
[[ "$version" =~ ^[0-9]+$ ]]
gc secrets add-iam-policy-binding "$secret" --role=roles/secretmanager.secretAccessor \
  --member="serviceAccount:pc-orders@$project.iam.gserviceaccount.com" >/dev/null
gc run services update poopclicker-orders --region=europe-central2 \
  --update-env-vars="PGS_CLIENT_ID=$client" --update-secrets="PGS_SECRET=$secret:$version"
