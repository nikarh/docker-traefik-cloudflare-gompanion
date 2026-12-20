#!/usr/bin/env bash
# Checks that an image runs read-only, without capabilities, as nobody, and that it can make HTTPS requests (the CA
# bundle is in place): it polls "Traefik" at https://github.com, which answers 404 over TLS, and the log must say so.
#
#   scripts/image-check.sh <image>
set -euo pipefail

image=$1
name=gompanion-check
trap 'docker rm -f "$name" >/dev/null 2>&1 || true' EXIT

user=$(docker image inspect --format '{{.Config.User}}' "$image")
if [[ $user != 65534:65534 ]]; then
  echo "$image: runs as '$user', not 65534:65534" >&2
  exit 1
fi

docker run -d --name "$name" --read-only --cap-drop=ALL --security-opt no-new-privileges \
  -e CF_TOKEN=check -e TARGET_DOMAIN=lb.example.net -e DOMAIN1=example.net -e DOMAIN1_ZONE_ID=check \
  -e DRY_RUN=true -e ENABLE_DOCKER_POLL=false -e ENABLE_TRAEFIK_POLL=true -e TRAEFIK_POLL_URL=https://github.com \
  -e TRAEFIK_POLL_SECONDS=1 "$image" >/dev/null

ok=
for _ in $(seq 30); do
  logs=$(docker logs "$name" 2>&1)
  if grep -q 'Traefik API returned error 404' <<<"$logs"; then ok=1 && break; fi
  if grep -qE 'x509|certificate' <<<"$logs" || [[ $(docker inspect --format '{{.State.Running}}' "$name") != true ]]; then
    break
  fi
  sleep 1
done
if [[ -z $ok ]]; then
  docker logs "$name"
  echo "$image: FAIL" >&2
  exit 1
fi
echo "$image: ok"
