#!/usr/bin/env bash
set -euo pipefail
opts=(--project=poopclicker --region=europe-central2)
code=$(cat <<'PY'
import re
def report(*args):
    print("PC_DIAG", *args, flush=True)
stage="import"
try:
    import app, ledger
    stage="Firestore-read"
    app.heartbeat().get(timeout=12)
    report(stage,"OK")
except Exception as exc:
    report(stage,type(exc).__name__)
stage="credentials"
try:
    session=app.session()
    stage="IAM-or-network"
    def probe(method,url,params):
        global stage
        r=session.request(method,url,params=params,timeout=12,allow_redirects=False)
        stage="Play-response"
        report("Play",r.status_code)
        if r.status_code!=200:
            err=r.json().get("error",{})
            for entry in err.get("errors",[])+err.get("details",[]):
                reason=entry.get("reason","")
                if re.fullmatch(r"[a-zA-Z0-9_.-]{1,80}",reason):report("reason",reason)
            raise ValueError()
        return r.json()
    class Dry:
        def mark(self,*args):pass
    ledger.poll(probe,Dry())
    report("poll","OK")
except Exception as exc:
    report(stage,type(exc).__name__)
PY
)
name=$(gcloud run jobs execute poopclicker-refunds "${opts[@]}" --args="^|^-c|$code" --wait --format='value(metadata.name)')
name=${name##*/}
[[ $name =~ ^poopclicker-refunds-[a-z0-9]+$ ]] || exit 1
echo "$name"
for n in {1..5}; do
  sleep 4
  output=$(gcloud logging read "resource.type=cloud_run_job AND labels.\"run.googleapis.com/execution_name\"=\"$name\" AND textPayload:\"PC_DIAG\"" --project=poopclicker --order=asc --freshness=30m --format='value(textPayload)')
  if [[ -n $output ]]; then echo "$output"; exit 0; fi
done
echo "Logs not available yet"
