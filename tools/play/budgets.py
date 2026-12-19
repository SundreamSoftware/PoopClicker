"""Cloud Shell: python3 tools/play/budgets.py --apply. No billing link, no deployment."""
import json
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request

PROJECT = 'poopclicker'
NUMBER = '98121133899'
RUN = 'services/152E-C115-5142'
BILL = 'https://cloudbilling.googleapis.com/v1/'
API = 'https://billingbudgets.googleapis.com/v1/'


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def desired(cap):
    scope = dict(projects=['projects/' + NUMBER], calendarPeriod='MONTH',
                 creditTypesTreatment='EXCLUDE_ALL_CREDITS')
    item = dict(displayName='PoopClicker - ' + ('Cloud Run cap 35 PLN' if cap else 'Project alerts 50 PLN'),
                budgetFilter=scope,
                amount={'specifiedAmount': {'currencyCode': 'PLN', 'units': '35' if cap else '50'}},
                thresholdRules=[dict(thresholdPercent=x, spendBasis='CURRENT_SPEND') for x in (.5, .8, 1)],
                notificationsRule=dict(enableProjectLevelRecipients=True, disableDefaultIamRecipients=False))
    if cap:
        scope['services'] = [RUN]
        item['spendCap'] = dict(inputState='CONFIGURED')
    return item


def matches(item, goal):
    f = item.get('budgetFilter', {})
    n = item.get('notificationsRule', {})
    money = item.get('amount', {}).get('specifiedAmount', {})
    return (f.get('projects') in (['projects/' + NUMBER], ['projects/' + PROJECT])
            and f.get('services', []) == goal['budgetFilter'].get('services', [])
            and not any(f.get(k) for k in ('labels', 'subaccounts', 'resourceAncestors', 'customPeriod'))
            and f.get('calendarPeriod') == 'MONTH'
            and f.get('creditTypesTreatment') == 'EXCLUDE_ALL_CREDITS'
            and money.get('currencyCode') == 'PLN' and not money.get('nanos')
            and str(money.get('units')) == goal['amount']['specifiedAmount']['units']
            and ('spendCap' in item) == ('spendCap' in goal)
            and n.get('enableProjectLevelRecipients') and not n.get('disableDefaultIamRecipients')
            and sorted(t['thresholdPercent'] for t in item.get('thresholdRules', [])
                       if t.get('spendBasis', 'CURRENT_SPEND') == 'CURRENT_SPEND') == [.5, .8, 1])


def configure(request, apply):
    link = request(BILL + 'projects/' + PROJECT + '/billingInfo')
    account = link.get('billingAccountName', '')
    require(link.get('billingEnabled') and re.fullmatch('billingAccounts/[A-Z0-9-]+', account),
            'No active billing account linked to poopclicker.')
    info = request(BILL + account)
    require(info.get('open') and info.get('currencyCode') == 'PLN',
            'Account closed or currency not confirmed as PLN. No budgets created.')
    url = API + account + '/budgets'
    existing = []
    page = url
    while page:
        result = request(page)
        existing.extend(result.get('budgets', []))
        token = result.get('nextPageToken')
        page = url + '?' + urllib.parse.urlencode(dict(pageToken=token)) if token else None
    pending = []
    for cap in (True, False):
        goal = desired(cap)
        found = [i for i in existing if matches(i, goal)]
        if not found:
            for i in existing:
                f = i.get('budgetFilter', {})
                conflict = cap and 'spendCap' in i and RUN in f.get('services', []) and any(
                    p in f.get('projects', []) for p in ['projects/' + NUMBER, 'projects/' + PROJECT])
                require(not conflict and i.get('displayName') != goal['displayName'],
                        'Conflicting budget. Review Cloud Billing. Nothing overwritten.')
        pending.append((goal, found))
    ready = True
    for goal, found in pending:
        label = goal['displayName']
        if not found and not apply:
            print(label, 'MISSING')
            ready = False
            continue
        name = (found[0] if found else request(url, goal))['name']
        require(name.startswith(account + '/budgets/'), 'Unexpected budget resource')
        saved = request(API + name)
        require(matches(saved, goal), label + ' not verified. Check console before retrying.')
        if 'spendCap' in goal:
            state = saved['spendCap']
            print(label, state.get('outputState'), 'reconciling:', state.get('reconciling', False))
            ready &= state.get('outputState') == 'CONFIGURED' and not state.get('reconciling')
        else:
            print(label, 'VERIFIED')
    require(ready, 'Not ready. Check state before deploying. ENFORCED means usage is paused.')


def main():
    require(sys.argv[1:] in ([], ['--apply']), 'Use --apply to create missing budgets.')
    def cli(*args):
        return subprocess.check_output(['gcloud', *args, '--project=' + PROJECT], text=True).strip()
    require(cli('projects', 'describe', PROJECT, '--format=value(projectNumber)') == NUMBER,
            'Wrong project number')
    if '--apply' in sys.argv:
        subprocess.run(['gcloud', 'services', 'enable', 'cloudbilling.googleapis.com',
                        'billingbudgets.googleapis.com', '--project=' + PROJECT], check=True)
    token = cli('auth', 'print-access-token')

    def request(url, data=None):
        req = urllib.request.Request(url, json.dumps(data).encode() if data else None,
                                     {'Authorization': 'Bearer ' + token, 'x-goog-user-project': PROJECT,
                                      'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                return json.load(resp)
        except urllib.error.HTTPError as error:
            raise SystemExit(f'HTTP {error.code}: ' + json.load(error)['error']['message']) from None

    configure(request, '--apply' in sys.argv)


if __name__ == '__main__':
    main()
