# Security policy

This repository is public and describes my home infrastructure, so some things never go in it. This list grows as the lab does: each part of the roadmap adds the rules it needs.

## Never commit

- Passwords, API tokens and private keys
- `.env` files with real values
- Hardware identifiers: serial numbers, MAC addresses, license keys
- Anything that identifies my home connection: public IP, ISP account details, router logins

## If a secret is committed

Treat it as leaked, even if the commit is deleted afterwards:

1. Change or revoke the secret first.
2. Then clean it out of the repo.
3. Write up what happened in `docs/incidents/`.

## Reporting

If you spot something in this repo that should not be public, please open an issue without quoting the sensitive value.
