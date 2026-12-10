#!/bin/bash
# delete-pr-images.sh TAG: deletes the TAG and untagged versions of the -pr packages of
# IMAGES (comma separated) and of the OS images amiga-aros and amiga-apolloos
set -euo pipefail
tag=$1
IFS=, read -ra names <<<"$IMAGES,amiga-aros,amiga-apolloos"
for image in "${names[@]/%/-pr}"; do
    api="/users/pulchart/packages/container/$image"
    if ! versions=$(gh api --paginate "$api/versions" --jq '.[] | "\(.id) \(.metadata.container.tags | join(","))"' 2>&1); then
        grep -q "HTTP 404" <<<"$versions" || { echo "$image: $versions" >&2; exit 1; }
        echo "- $image: no package"
        continue
    fi
    # GHCR refuses to delete the last tagged version, so a package with only these images goes whole
    others=$(grep -v -e " $tag\$" -e " \$" <<<"$versions" || true)
    if [ -z "$others" ]; then
        gh api -X DELETE "$api"
        echo "- deleted the package \`$image\`"
        continue
    fi
    { grep -e " $tag\$" -e " \$" <<<"$versions" || true; } | while read -r id tags; do
        gh api -X DELETE "$api/versions/$id"
        echo "- deleted \`$image\` version $id ${tags:+\`$tags\`}"
    done
done
