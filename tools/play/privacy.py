"""Render only after the operator has confirmed the actual practices and contact."""
import datetime
import hashlib
import html
import re
from pathlib import Path


def render(template, values):
    fields = set(re.findall(r'{{(\w+)}}', template))
    if not fields or any(not values.get(field, '').strip() for field in fields):
        raise ValueError('Missing policy text')
    if not re.fullmatch(r'[\w.+-]+@[\w.-]+\.[a-zA-Z]{2,}', values['EMAIL']):
        raise ValueError('Invalid contact')
    return re.sub(r'{{(\w+)}}', lambda m: html.escape(values[m[1]].strip()), template).encode()


if __name__ == '__main__':
    values = {'DATE': datetime.date.today().isoformat(),
              'CONTROLLER': input('Pełna firma i adres do kontaktu publicznego > '),
              'EMAIL': input('Publiczny e-mail do spraw prywatności > ')}
    for lang in ('PL', 'EN'):
        values['DETAILS_'+lang] = input(f'{lang} • odbiorcy, retencja dla usług i logów, transfery poza EOG i zabezpieczenia > ')
    page = render(Path(__file__).with_suffix('.html').read_text(encoding='utf-8'), values)
    target = Path('artifacts/privacy/index.html')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(page)
    print(target, 'PRIVACY_SHA256', hashlib.sha256(page).hexdigest())
