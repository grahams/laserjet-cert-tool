#!/bin/bash
#
# Issue (first run) or renew (subsequent runs) the printer's certificate.
# Deployment is handled by acme.sh's hp_ews deploy hook, which is recorded
# against the domain on the first issuance and then runs automatically on
# every renewal.

set -euo pipefail

cd "$(dirname "$0")"

if [ ! -f .env ]; then
    echo ".env file does not exist.  Please see .env.example for guidance" >&2
    exit 1
fi

# Export everything .env sets, so acme.sh and its plugins can see it.
set -a
# shellcheck disable=SC1091
source ./.env
set +a

ACME_SH="${ACME_SH:-${HOME}/.acme.sh/acme.sh}"

if [ ! -x "$ACME_SH" ]; then
    echo "acme.sh not found at ${ACME_SH}" >&2
    echo "Install it with: curl https://get.acme.sh | sh" >&2
    exit 1
fi

if [ ! -e "${HOME}/.acme.sh/deploy/hp_ews.sh" ]; then
    echo "The hp_ews deploy hook is not installed in ${HOME}/.acme.sh/deploy/" >&2
    echo "See the README for installation instructions." >&2
    exit 1
fi

if [ -d "${HOME}/.acme.sh/${DOMAIN_NAME}" ]; then
    # Renews only if the certificate is actually due, then runs the deploy
    # hook saved against the domain. A no-op otherwise.
    "$ACME_SH" --cron
else
    "$ACME_SH" --issue \
        --server letsencrypt \
        -k 4096 -ak 4096 \
        --dns "$ACME_DNSAPI_PLUGIN" \
        -d "$DOMAIN_NAME" \
        --deploy-hook hp_ews
fi
