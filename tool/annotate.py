"""Turns a build log into a GitHub annotation so failures are readable via the API."""
import re, sys

path, title = sys.argv[1], sys.argv[2]
lines = open(path, errors='replace').read().splitlines()
keep = [l for l in lines if re.search(r'error|Error|FAILURE|went wrong|warning|Exception|e: |Failed|FAILED|\[E\]', l)]
body = keep[:80] if keep else lines[-60:]
msg = '\n'.join(body)[:30000]
msg = msg.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
print(f'::error title={title}::{msg}')
