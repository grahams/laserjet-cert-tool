# laserjet-cert-tool

A tool for obtaining and deploying an ACME certificate to an HP LaserJet Pro MFP M479fdw
using [acme.sh](https://github.com/acmesh-official/acme.sh).

There's a good chance this will work on other modern HP printers running the same stack,
but I only have one printer to test.

The deployment half of this used to be a hand-rolled `openssl` + `curl` sequence in
`renewAcmeCert.sh`. It is now a proper acme.sh deploy hook, `hp_ews`, submitted upstream as
[acmesh-official/acme.sh#7198](https://github.com/acmesh-official/acme.sh/pull/7198).
`renewAcmeCert.sh` is just a thin wrapper that issues or renews the certificate and lets
acme.sh do the rest.

## Using the hook on its own

You don't need this repo. With acme.sh installed:

```sh
export HP_EWS_PASSWORD=mysecret
export HP_EWS_INSECURE=1   # see the note below
acme.sh --deploy -d printer.example.com --deploy-hook hp_ews
```

The hook builds a PKCS#12 bundle from the certificate, its key and the CA chain, then
POSTs it to the printer's Embedded Web Server at
`/Security/DeviceCertificates/NewCertWithPassword/Upload`. It expects HTTP 201 back.

| Variable | | |
|---|---|---|
| `HP_EWS_PASSWORD` | required | EWS administrator password |
| `HP_EWS_HOST` | optional | IP or hostname of the printer. Defaults to the certificate's domain |
| `HP_EWS_USERNAME` | optional | EWS administrator user. Defaults to `admin` |
| `HP_EWS_PFX_PASSWORD` | optional | Password for the generated PKCS#12 bundle. Random per run if unset |
| `HP_EWS_INSECURE` | optional | Set to any non-empty value to skip TLS verification when talking to the printer. acme.sh's global `HTTPS_INSECURE` is honoured too |

acme.sh saves these against the domain after the first successful deploy, so they only
have to be set once.

### About `HP_EWS_INSECURE`

The hook connects to the printer over HTTPS, and on the first deploy the printer is still
serving its own self-signed certificate — so verification fails and you need
`HP_EWS_INSECURE` set. If the printer previously got a certificate from the older version of
this tool you will also need it, because that version uploaded the leaf certificate with no
intermediate, leaving the printer unable to present a verifiable chain. After one
successful run with the hook the chain is complete and you can drop the variable.

## Using this repo

Copy `.env.example` to `.env` and edit its values.

Install the deploy hook. Once #7198 lands, any acme.sh new enough to ship `hp_ews` needs
nothing here. Until then, drop it in yourself:

```sh
curl -o ~/.acme.sh/deploy/hp_ews.sh \
  https://raw.githubusercontent.com/grahams/acme.sh/deploy-hook-hp-ews/deploy/hp_ews.sh
```

Then run `./renewAcmeCert.sh`. The first run issues the certificate and records `hp_ews` as
the domain's deploy hook; later runs renew and redeploy only when the certificate is
actually due, so it is safe to run from cron:

```
03 05 13,27 * * /home/grahams/src/hp-cert/renewAcmeCert.sh
```

Certificates live in `~/.acme.sh/<domain>/`, managed by acme.sh. Nothing is written into
this directory.

## Verifying

```sh
openssl s_client -connect printer.example.com:443 </dev/null
```

Look for `Verify return code: 0 (ok)`, and for the intermediate being presented alongside
the leaf. The printer restarts its web server a few seconds after the upload.
