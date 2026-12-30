#!/usr/bin/env bash
set -euo pipefail
image=${1:?}
platform=${2:?}
tag=${3:?}
opts=(--network none --platform "$platform" --tmpfs /data)

marker=$(docker run --rm "${opts[@]}" --entrypoint cat "$image" /app/crawl-tag)
[[ $marker == "$tag" ]] || { echo "Expected $tag, found marker $marker" >&2; exit 1; }
version=$(docker run --rm "${opts[@]}" --entrypoint ./crawl "$image" -version)
read -r first_line <<< "$version"
echo "$first_line"
expected=$tag
if [[ $tag =~ ^ref-[0-9a-f]{40}$ ]]; then
  expected=$(docker run --rm "${opts[@]}" --entrypoint cat "$image" /app/crawl-version)
  [[ -n $expected ]]
fi
[[ $first_line == "Crawl version $expected" ]] || { echo "Expected Crawl version $expected" >&2; exit 1; }

# Use the real entrypoint with ephemeral saves. No host ports or network access.
server=$(docker create "${opts[@]}" -e DCSS_BIND_ADDRESS=127.0.0.1 "$image")
cleanup() {
  if (( $? != 0 )); then docker logs --tail 50 "$server" >&2 || true; fi
  docker rm -fv "$server" >/dev/null
}
trap cleanup EXIT
docker start "$server" >/dev/null

docker exec -i "$server" python - <<'PY'
from http.client import HTTPConnection
from time import monotonic, sleep

deadline = monotonic() + 15
while True:
    client = HTTPConnection("127.0.0.1", 8080, timeout=5)
    try:
        client.request("GET", "/")
        break
    except ConnectionRefusedError:
        if monotonic() >= deadline:
            raise SystemExit("WebTiles did not start")
        sleep(0.2)

response = client.getresponse()
page = response.read()
if response.status != 200 or b'id="lobby"' not in page:
    raise SystemExit(f"Expected the WebTiles lobby, got HTTP {response.status}")
if b'class="dcss-title"' not in page or b'aria-label="Dungeon Crawl Stone Soup"' not in page:
    raise SystemExit("Missing custom DCSS banner")
client.request("GET", "/static/scripts/app.js")
asset = client.getresponse()
if (asset.status != 200 or not asset.headers.get_content_type().endswith("/javascript")
        or not asset.read().strip()):
    raise SystemExit(f"WebTiles app.js unavailable (HTTP {asset.status})")
print("WebTiles lobby, custom banner and app.js passed")
PY
