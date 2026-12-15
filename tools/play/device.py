"""Read-only, local physical-device sampling. Never export serials, logs, receipts or saves."""
import argparse
import json
import re
import subprocess
import sys
import time

from prepare import PACKAGE


def adb(*args):
    return subprocess.check_output(['adb', '-d', 'shell', *args], timeout=20, text=True).strip()


def sample(count, delay):
    if adb('getprop', 'ro.kernel.qemu') == '1':
        sys.exit('Physical USB device required')
    details = adb('dumpsys', 'package', PACKAGE)
    code = re.search(r'versionCode=(\d+)', details)
    if not code or 'installerPackageName=com.android.vending' not in details:
        sys.exit('Install from Google Play internal and launch the game')
    print(json.dumps({'api': int(adb('getprop', 'ro.build.version.sdk')),
                      'versionCode': int(code[1]), 'resolution': adb('wm', 'size')}))
    start = time.monotonic()
    pid = adb('pidof', PACKAGE)
    for i in range(count):
        if not pid or pid != adb('pidof', PACKAGE):
            sys.exit('Process changed. Check for restart or crash.')
        memory = adb('dumpsys', 'meminfo', PACKAGE)
        total = re.search(r'TOTAL PSS:\s*(\d+)|\bTOTAL\s+(\d+)', memory)
        graphics = re.search(r'Graphics:\s*(\d+)', memory)
        if not total:
            sys.exit('Unable to read PSS on this device')
        print(json.dumps({'seconds': round(time.monotonic()-start), 'pss_kib': int(total[1] or total[2]),
                          'graphics_kib': int(graphics[1]) if graphics else None}), flush=True)
        if i+1 < count:
            time.sleep(delay)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--samples', type=int, default=30)
    parser.add_argument('--delay', type=int, default=10)
    args = parser.parse_args()
    if args.samples < 1 or args.delay < 1:
        parser.error('positive values required')
    sample(args.samples, args.delay)
