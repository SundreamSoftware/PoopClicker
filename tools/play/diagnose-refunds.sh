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
def run():
    import requests
    from google.auth.transport.requests import Request
    c=app.session().credentials
    if c.service_account_email!="pc-receipts@poopclicker.iam.gserviceaccount.com" or ledger.PACKAGE!="pl.sundreamsoftware.poopclicker":
        report("target-mismatch")
        return
    c.refresh(Request())
    report("mint OK",c.service_account_email,ledger.PACKAGE)
    base="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/"+ledger.PACKAGE
    for label,path in [
        ("catalog","/oneTimeProducts?pageSize=1"),
        ("purchase-synthetic","/purchases/productsv2/tokens/pc-diagnostic-not-a-real-order"),
        ("refund-min","/purchases/voidedpurchases"),
        ("refund-job","/purchases/voidedpurchases?type=0&maxResults=1000&includeQuantityBasedPartialRefund=true")]:
        try:
            r=requests.get(base+path,headers={"Authorization":"Bearer "+c.token},timeout=12,allow_redirects=False)
            report(label,r.status_code)
            if r.status_code>=400:
                err=r.json().get("error",{})
                for item in err.get("errors",[])+err.get("details",[]):
                    reason=item.get("reason","")
                    if re.fullmatch(r"[a-zA-Z0-9_.-]{1,80}",reason):
                        report(label,reason)
        except Exception as exc:
            report(label,type(exc).__name__)
try:
    run()
except Exception as exc:
    report("credentials",type(exc).__name__)
report("END")
PY
)
name=$(gcloud run jobs execute poopclicker-refunds "${opts[@]}" --args="^|^-c|$code" --wait --format='value(metadata.name)')
name=${name##*/}
[[ $name =~ ^poopclicker-refunds-[a-z0-9]+$ ]] || exit 1
echo "$name"
for _ in {1..12}; do
  sleep 4
  output=$(gcloud logging read "resource.type=cloud_run_job AND labels.\"run.googleapis.com/execution_name\"=\"$name\" AND textPayload:\"PC_DIAG\"" --project=poopclicker --order=asc --freshness=30m --format='value(textPayload)')
  if [[ $output == *"PC_DIAG END"* ]]; then echo "$output"; exit 0; fi
done
echo "Logs not available yet"
