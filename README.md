# traefik-cloudflare-gompanion

[![CI](https://github.com/nikarh/docker-traefik-cloudflare-gompanion/actions/workflows/ci.yml/badge.svg)](https://github.com/nikarh/docker-traefik-cloudflare-gompanion/actions/workflows/ci.yml)
[![Security](https://github.com/nikarh/docker-traefik-cloudflare-gompanion/actions/workflows/security.yml/badge.svg)](https://github.com/nikarh/docker-traefik-cloudflare-gompanion/actions/workflows/security.yml)
[![Latest Version](https://img.shields.io/github/v/tag/nikarh/docker-traefik-cloudflare-gompanion?sort=semver&label=latest%20version)](https://github.com/nikarh/docker-traefik-cloudflare-gompanion/releases/latest)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

A Go rewrite of [tiredofit/docker-traefik-cloudflare-companion](https://github.com/tiredofit/docker-traefik-cloudflare-companion) with drop-in environment compatibility.

## Why this project

This image keeps the behavior of the original tool, but focuses on hardened runtime defaults:
- Static Go binary instead of Python runtime.
- `scratch` final image with very small footprint (typically under 10 MB).
- CA certificate bundle is included in the runtime image for HTTPS calls.
- Runs as non-root user `65534:65534` by default.
- Works in read-only containers because it does not require writing to disk.

These choices reduce attack surface, reduce dependency chain size, and make production hardening easier.

## Compatibility scope

- Supports Traefik v1 and v2 label discovery from Docker containers.
- Supports Docker Swarm service discovery.
- Supports Traefik API polling mode.
- Supports the original Cloudflare DNS sync behavior with `DRY_RUN` and `REFRESH_ENTRIES`.
- Supports all original environment variables.
- Handles Traefik API failures (error pages, invalid JSON, transient request errors) without crashing the service.

## Container tags

Published image: `ghcr.io/nikarh/docker-traefik-cloudflare-gompanion`, for `linux/amd64`, `linux/arm64/v8` and
`linux/arm/v7`.

Main branch tags:
- `:main` latest build from `main`.
- `:sha-<commit>` immutable commit build.

Release tags:
- `:v<major>.<minor>.<patch>` release git tag (for example `:v1.2.3`).
- `:<major>.<minor>.<patch>` exact semver image tag (`:1.2.3`).
- `:<major>.<minor>` moving minor line (`:1.2`).
- `:<major>` moving major line (`:1`).
- `:latest` the latest released version.

Releases are made by hand with the Release workflow (patch, minor or major), which updates `CHANGELOG.md`, tags the
commit and creates the GitHub release; the image of a release, like every build of `main`, is pushed only once its
commit is on `main`.

### Verifying an image

Every image carries an SBOM and SLSA provenance of each platform from BuildKit, and GitHub's signed attestations: the
provenance of the image, and an SPDX SBOM of each platform.

```sh
gh attestation verify oci://ghcr.io/nikarh/docker-traefik-cloudflare-gompanion:latest \
  -R nikarh/docker-traefik-cloudflare-gompanion
gh attestation verify oci://ghcr.io/nikarh/docker-traefik-cloudflare-gompanion:latest \
  -R nikarh/docker-traefik-cloudflare-gompanion --predicate-type https://spdx.dev/Document/v2.3
```

## Runtime user and Docker socket access

The container runs as `uid:gid 65534:65534`.

If you mount the host Docker socket directly, this user must have permission to access that socket. On many hosts this requires custom group mapping or running as a different uid/gid.

Mounting `/var/run/docker.sock` directly is a major security risk and strongly discouraged. It effectively grants privileged host control to the container.

Recommended pattern is [11notes/docker-socket-proxy](https://github.com/11notes/docker-socket-proxy), exposing only the API surface you actually need.

## Docker Compose

Reference example: [`examples/docker-compose.yml`](examples/docker-compose.yml)

This example runs `traefik-cloudflare-gompanion` behind socket-proxy, in read-only mode, and uses Docker secrets for Cloudflare credentials.

## Secrets and environment variable behavior

This project supports all original env vars and secret patterns.

### Secret resolution order

For any secret-enabled variable (for example `CF_TOKEN`, `CF_EMAIL`, `DOMAIN1_ZONE_ID`), value resolution is:

1. `<VAR>_FILE` path, then `<var>_FILE` path.
2. Docker default secret paths:
   - `/run/secrets/<VAR>`
   - `/run/secrets/<var>`
3. Environment variable values:
   - `<VAR>`
   - `<var>`

If `<VAR>_FILE` contains a plain name instead of absolute path, `/run/secrets/<name>` is also attempted.

This means you can use either explicit `_FILE` env vars or plain Docker secret names in `/run/secrets`.

## Cloudflare auth modes and common pitfall

Cloudflare has two auth modes, and this project keeps the same behavior as the original tool:

1. Token mode (recommended):
   - set `CF_TOKEN` to your API token
   - do not set `CF_EMAIL`
2. Global API key mode:
   - set `CF_EMAIL`
   - set `CF_TOKEN` to your Global API Key

Important: if `CF_EMAIL` is set while `CF_TOKEN` contains a scoped API token, Cloudflare will reject auth. This is a common misconfiguration and is easy to miss when migrating setups.

If you use scoped tokens, leave `CF_EMAIL` unset.

## Environment variables

All original environment variables are supported.

| Variable | Default | Description |
|---|---:|---|
| `CF_TOKEN` / `CF_TOKEN_FILE` | | Cloudflare API token (required) |
| `CF_EMAIL` / `CF_EMAIL_FILE` | | Optional Cloudflare email for global key mode |
| `TARGET_DOMAIN` | | DNS target value for records (required) |
| `DOMAIN1`, `DOMAIN2`, ... | | Domain(s) to manage |
| `DOMAINn_ZONE_ID` / `DOMAINn_ZONE_ID_FILE` | | Cloudflare zone ID (required per domain) |
| `DOMAINn_PROXIED` | `FALSE` | Whether records are proxied |
| `DOMAINn_TTL` | `DEFAULT_TTL` | TTL for records |
| `DOMAINn_TARGET_DOMAIN` | `TARGET_DOMAIN` | Per-domain target override |
| `DOMAINn_COMMENT` | | Optional record comment |
| `DOMAINn_EXCLUDED_SUB_DOMAINS` | | Comma-separated excluded subdomains |
| `DRY_RUN` | `FALSE` | Print intended updates without applying |
| `DEFAULT_TTL` | `1` | Default Cloudflare TTL |
| `RC_TYPE` | `CNAME` | DNS record type |
| `ENABLE_DOCKER_POLL` | `TRUE` | Enable Docker inspection and events |
| `DOCKER_SWARM_MODE` | `FALSE` | Enable swarm service discovery |
| `DOCKER_CA_CERT_FILE` | | Custom CA certificate file used for Docker HTTPS/TCP connections |
| `DOCKER_INSECURE_SKIP_VERIFY` | `FALSE` | Disable TLS certificate verification for Docker HTTPS/TCP connections |
| `TRAEFIK_VERSION` | `2` | `1` or `2` rule parsing logic |
| `TRAEFIK_FILTER` | | Optional value regex for filtered discovery |
| `TRAEFIK_FILTER_LABEL` | `traefik.constraint` | Label key regex used with `TRAEFIK_FILTER` |
| `ENABLE_TRAEFIK_POLL` | `FALSE` | Enable Traefik API polling |
| `TRAEFIK_POLL_URL` | | Base URL for Traefik API |
| `TRAEFIK_POLL_SECONDS` | `60` | Poll interval |
| `TRAEFIK_POLL_CA_CERT_FILE` | | Custom CA certificate file for Traefik polling HTTPS requests |
| `TRAEFIK_POLL_INSECURE_SKIP_VERIFY` | `FALSE` | Disable TLS certificate verification for Traefik polling HTTPS requests |
| `TRAEFIK_INCLUDED_HOSTn` | `.*` | Include host regex list |
| `TRAEFIK_EXCLUDED_HOSTn` | | Exclude host regex list |
| `REFRESH_ENTRIES` | `FALSE` | Force update when content already matches |
| `LOG_LEVEL` | `INFO` | `DEBUG`, `VERBOSE`, `NOTICE`, `INFO`, `WARN`, `ERROR` |

## Quick run example

```bash
docker run --rm --read-only \
  -e CF_TOKEN=... \
  -e TARGET_DOMAIN=lb.example.net \
  -e DOMAIN1=example.net \
  -e DOMAIN1_ZONE_ID=... \
  -v /var/run/docker.sock:/var/run/docker.sock \
  ghcr.io/nikarh/docker-traefik-cloudflare-gompanion:main
```

## Acknowledgement

Huge thanks to [tiredofit/docker-traefik-cloudflare-companion](https://github.com/tiredofit/docker-traefik-cloudflare-companion) and its maintainers.

This project is, for the most part, a direct rewrite of that codebase from Python into Go, with compatibility and runtime-hardening improvements on top.

## License

MIT. See [`LICENSE`](LICENSE).
