#!/usr/bin/env bash
# Uploads a staged Maven repository directory as one Central Portal deployment.
set -euo pipefail

STAGING="${1:?usage: publish-central.sh <staging-dir> <deployment-name>}"
NAME="${2:?usage: publish-central.sh <staging-dir> <deployment-name>}"
: "${MAVEN_USERNAME:?MAVEN_USERNAME is required}"
: "${MAVEN_PASSWORD:?MAVEN_PASSWORD is required}"

STAGING="$(cd "$STAGING" && pwd)"
BUNDLE="$(dirname "$STAGING")/central-bundle.zip"
AUTH="$(printf '%s:%s' "$MAVEN_USERNAME" "$MAVEN_PASSWORD" | base64 -w0)"
NAME_ENCODED="${NAME// /%20}"

# Remove repository-only metadata and generate any missing checksums (Maven writes them, Gradle may not).
find "$STAGING" \( -name 'maven-metadata*.xml' -o -name '_remote.repositories' -o -name '.locks' \) -exec rm -rf {} +
while IFS= read -r -d '' file; do
    [[ -f "$file.md5" ]] || md5sum "$file" | cut -d' ' -f1 > "$file.md5"
    [[ -f "$file.sha1" ]] || sha1sum "$file" | cut -d' ' -f1 > "$file.sha1"
done < <(find "$STAGING" -type f \
    ! -name '*.asc' ! -name '*.md5' ! -name '*.sha1' ! -name '*.sha256' ! -name '*.sha512' -print0)

rm -f "$BUNDLE"
(cd "$STAGING" && zip -qr "$BUNDLE" .)

DEPLOYMENT_ID="$(
    curl -fsS --request POST \
        --header "Authorization: Bearer $AUTH" \
        --form "bundle=@$BUNDLE" \
        "https://central.sonatype.com/api/v1/publisher/upload?name=$NAME_ENCODED&publishingType=AUTOMATIC"
)"
echo "Central deployment: $DEPLOYMENT_ID"

for _ in $(seq 1 180); do
    STATUS="$(curl -fsS --request POST \
        --header "Authorization: Bearer $AUTH" \
        "https://central.sonatype.com/api/v1/publisher/status?id=$DEPLOYMENT_ID")"
    STATE="$(printf '%s' "$STATUS" | sed -n 's/.*"deploymentState" *: *"\([^"]*\)".*/\1/p')"
    case "$STATE" in
        PUBLISHING|PUBLISHED) echo "Central deployment accepted ($STATE)"; exit 0 ;;
        FAILED) echo "Central deployment failed: $STATUS" >&2; exit 1 ;;
    esac
    echo "Central deployment state: ${STATE:-unknown}"
    sleep 10
done

echo "Timed out waiting for Central deployment $DEPLOYMENT_ID" >&2
exit 1
