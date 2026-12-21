#!/usr/bin/env bash
# Run in Google Cloud Shell from a reviewed checkout. Never uploads an AAB.
set -euo pipefail
cd "$(dirname "$0")/../.."
project=poopclicker
number=98121133899
region=europe-central2
app=1:98121133899:android:c020262f93d7a544c6c2ce
runtime=pc-orders@$project.iam.gserviceaccount.com
receipt=pc-receipts@$project.iam.gserviceaccount.com
clock=pc-scheduler@$project.iam.gserviceaccount.com
job=poopclicker-refunds
service=poopclicker-orders
repo=pc-billing
gc() { gcloud "$@" --project="$project" --quiet; }
fail() { echo "$*" >&2; exit 1; }
case "${1:-}" in
  setup|deploy|deploy-cloud|deploy-locked|check-locked|check) ;;
  *) fail 'Usage: bash tools/play/cloud-run.sh setup|deploy|deploy-cloud|deploy-locked|check-locked|check' ;;
esac
[[ $(gc projects describe "$project" --format='value(projectNumber)') == "$number" ]] || fail 'Wrong or inaccessible Firebase project'
if [[ $1 == setup ]]; then
  [[ $(gc billing projects describe "$project" --format='value(billingEnabled)') =~ ^[Tt]rue$ ]] || fail 'Verify billing for poopclicker in Firebase first'
  gc services enable iam.googleapis.com iamcredentials.googleapis.com androidpublisher.googleapis.com \
    run.googleapis.com artifactregistry.googleapis.com cloudscheduler.googleapis.com \
    firebaseappcheck.googleapis.com firestore.googleapis.com
fi
db=$(gc firestore databases describe --database='(default)' --format=json)
jq -e --arg r "$region" '.type=="FIRESTORE_NATIVE" and .locationId==$r' <<<"$db" >/dev/null || \
  fail "Expected Native Firestore (default) in $region. Found $(jq -r '.locationId' <<<"$db"). Review region before proceeding."
if [[ $1 == setup ]]; then
  for email in "$runtime" "$receipt" "$clock"; do
    gc iam service-accounts describe "$email" >/dev/null 2>&1 || gc iam service-accounts create "${email%%@*}"
  done
  gc artifacts repositories describe "$repo" --location="$region" >/dev/null 2>&1 || \
    gc artifacts repositories create "$repo" --repository-format=docker --location="$region"
  gc projects add-iam-policy-binding "$project" --member="serviceAccount:$runtime" \
    --role=roles/datastore.user --condition=None >/dev/null
  gc iam service-accounts add-iam-policy-binding "$receipt" --member="serviceAccount:$runtime" \
    --role=roles/iam.serviceAccountTokenCreator >/dev/null
  echo "Give Play billing permissions for PoopClicker only to $receipt, then run deploy."
  exit 0
fi
if [[ $1 == deploy || $1 == deploy-cloud || $1 == deploy-locked ]]; then
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  mkdir "$work/context" "$work/docker"
  cp server/play/{Dockerfile,app.py,cloud.py,ledger.py,requirements.txt} "$work/context/"
  host=$region-docker.pkg.dev
  image=$host/$project/$repo/orders:$(git rev-parse --short=12 HEAD)-$(date +%s)
  if [[ $1 != deploy ]]; then
    gc services enable cloudbuild.googleapis.com
    cat > "$work/build.yaml" <<EOF
steps:
- name: 'gcr.io/cloud-builders/docker'
  args: ['build', '-t', '$image', '.']
images: ['$image']
options:
  logging: CLOUD_LOGGING_ONLY
EOF
    gc builds submit "$work/context" --config="$work/build.yaml" --region="$region" \
      --gcs-source-staging-dir="gs://${project}_${region}_cloudbuild/source" --suppress-logs
    digest=$(gc artifacts docker images describe "$image" --format='value(image_summary.digest)')
    [[ $digest =~ ^sha256:[0-9a-f]{64}$ ]] || fail 'Missing Cloud Build image digest'
    image="$host/$project/$repo/orders@$digest"
  else
    docker build -t "$image" "$work/context"
    export DOCKER_CONFIG="$work/docker"
    gc auth print-access-token | docker login -u oauth2accesstoken --password-stdin "https://$host"
    docker push "$image"
    image=$(docker inspect --format='{{index .RepoDigests 0}}' "$image")
    [[ "$image" == "$host/$project/$repo/orders@sha256:"* ]] || fail 'Missing image digest'
  fi
  common=(--region="$region" --image="$image" --service-account="$runtime" --cpu=1 --memory=512Mi)
  env_vars="FIREBASE_APP_ID=$app,BILLING_ENABLED=false"
  if [[ $1 != deploy-locked ]]; then
    gc run jobs deploy "$job" "${common[@]}" --command=python --args=app.py,refunds \
      --set-env-vars="PLAY_RECEIPT_ACCOUNT=$receipt" --tasks=1 --max-retries=2 --task-timeout=300s
    gc run jobs execute "$job" --region="$region" --wait
    gc run jobs add-iam-policy-binding "$job" --region="$region" \
      --member="serviceAccount:$clock" --role=roles/run.invoker >/dev/null
    action=create; header=--headers
    if gc scheduler jobs describe "$job" --location="$region" >/dev/null 2>&1; then action=update; header=--update-headers; fi
    gc scheduler jobs "$action" http "$job" --location="$region" --schedule='0 * * * *' --time-zone=UTC \
      --uri="https://run.googleapis.com/v2/projects/$project/locations/$region/jobs/$job:run" \
      --http-method=POST --oauth-service-account-email="$clock" --message-body='{}' \
      "$header"='Content-Type=application/json'
    env_vars="FIREBASE_APP_ID=$app,BILLING_ENABLED=true,PLAY_RECEIPT_ACCOUNT=$receipt"
  fi
  gc run deploy "$service" "${common[@]}" --min=0 --max=3 --concurrency=2 --cpu-throttling \
    --no-invoker-iam-check --timeout=45s \
    --update-env-vars="$env_vars"
fi
url=$(gc run services describe "$service" --region="$region" --format='value(status.url)')
[[ $url =~ ^https://[a-z0-9.-]+\.run\.app$ ]] || fail 'Invalid service URL'
if [[ $1 == deploy-locked || $1 == check-locked ]]; then
  curl -fsS --max-time 60 "$url/live" | jq -e \
    '.billing_enabled==false and .package=="pl.sundreamsoftware.poopclicker"' >/dev/null
  for op in health verify settle sync; do
    method=POST
    if [[ $op == health ]]; then method=GET; fi
    result=$(curl -sS --max-time 30 -w '%{http_code}' -X "$method" "$url/$op")
    [[ ${result: -3} == 503 ]] || fail "$op did not return 503"
    jq -e '.error=="billing_disabled"' <<<"${result%???}" >/dev/null || fail "$op lock missing"
  done
  echo "LOCKED OK: billing disabled. Service URL=$url"
  exit 0
fi
hash=$(printf %s "$app" | sha256sum | cut -d' ' -f1)
curl -fsS --max-time 60 "$url/health" | jq -e --arg h "$hash" \
  '.configured==true and .version==1 and .package=="pl.sundreamsoftware.poopclicker" and .app==$h' >/dev/null
for op in verify settle sync; do
  status=$(curl -sS --max-time 30 -o /dev/null -w '%{http_code}' -X POST "$url/$op")
  [[ $status == 403 ]] || fail "$op returned $status without App Check"
done
[[ $(gc scheduler jobs describe "$job" --location="$region" --format='value(state)') == ENABLED ]] || fail 'Scheduler inactive'
echo "Health, App Check rejection and scheduler state OK. BILLING_URL=$url"
