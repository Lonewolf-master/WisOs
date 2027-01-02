#!/bin/bash
# Publishes the tested image of "main" under the newest number in RELEASES.md.
# Usage: release.sh FOLDER IMAGE        (log in to Docker first)
# A number that is already on Docker Hub is never replaced: then only "dev" moves.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
read_release() { "$here/../release.py" "$1"; }
folder="$1" image="$2"
version="$(read_release version)"
answer="$(curl -sS --retry 3 -o /dev/null -w '%{http_code}' "https://hub.docker.com/v2/repositories/$image/tags/$version")"
case "$answer" in
    404) read -ra tags <<<"$(read_release tags)" ;;
    200)
        echo "::warning::WisOs $version is published already. This build becomes \"dev\". For a new release, add a number to RELEASES.md."
        tags=(dev)
        ;;
    *) echo "Docker Hub answered $answer; nothing was published." >&2; exit 1 ;;
esac
VERSION="$version" ABOUT="$(read_release about)" "$here/publish.sh" "$folder" "$image" "${tags[@]}"
if [[ "${tags[0]}" == dev ]]; then exit 0; fi

# The page on Docker Hub. The image is out already, so a refusal is only a warning.
python3 - "$image" <<'PY' || echo "::warning::The text on Docker Hub was not changed. The access token may need the right to do that."
import json, os, subprocess, sys, urllib.request
def ask(method, path, data, key=""):
    head = {"Content-Type": "application/json", **({"Authorization": f"Bearer {key}"} if key else {})}
    with urllib.request.urlopen(urllib.request.Request("https://hub.docker.com/v2/" + path, json.dumps(data).encode(), head, method=method), timeout=30) as answer:
        return json.load(answer)
image = sys.argv[1]
key = ask("POST", "auth/token", {"identifier": image.split("/")[0], "secret": os.environ["TOKEN"]})["access_token"]
text = subprocess.run(["image/release.py", "text"], check=True, capture_output=True, text=True).stdout
ask("PATCH", f"repositories/{image}/", {"full_description": text}, key)
print("The page on Docker Hub tells what is new.")
PY
