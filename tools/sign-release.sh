#!/bin/sh
# make release VERSION=vX.Y.Z: sign the draft release's para-manifest.json
# through websign and publish the release.
#
# The release workflow (gh workflow run release.yml -f version=vX.Y.Z) builds
# and makes the draft; nothing in CI can sign. The key is dun's
# (0B8E69E68561D609, shared with raglit and corrallm), kept in Carl's
# 1Password: websign asks him in the browser, and .env.local holds this
# repo's websign token (websign enroll -product para). The trusted comment
# "para vX.Y.Z manifest" is what para upgrade checks: the key is shared.
#
# The manifest must verify with the TAG's key: release/minisign.pub, or, for
# a bridge release, release/bridge.pub (the previous key, which the installs
# before it trust). A bridge is signed by bridge.yml, not here; a draft
# whose signature already verifies is published without signing again.
set -eu
v=${1:-}
fail() { echo "make release: $*" >&2; exit 1; }
echo "$v" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' || fail "VERSION=vX.Y.Z (the draft's tag)"
for c in gh jq minisign websign; do command -v $c >/dev/null 2>&1 || fail "$c is not on PATH"; done
[ "$(gh release view "$v" --json isDraft -q .isDraft 2>/dev/null)" = true ] \
	|| fail "$v is not a draft release (gh workflow run release.yml -f version=$v makes it)"
git rev-parse -q --verify "refs/tags/$v" >/dev/null || git fetch -q origin "refs/tags/$v:refs/tags/$v" \
	|| fail "no tag $v here"

d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
bridge=
if git cat-file -e "$v:release/bridge.pub" 2>/dev/null; then
	git show "$v:release/bridge.pub" >"$d/key.pub"
	bridge=1
else
	git show "$v:release/minisign.pub" >"$d/key.pub"
fi
gh release download "$v" -D "$d" -p para-manifest.json
m=$d/para-manifest.json
[ "$(jq -r .product "$m")" = para ] || fail "the draft's manifest is not para's"
[ "$(jq -r .version "$m")" = "$v" ] || fail "the draft's manifest is $(jq -r .version "$m"), not $v"
comment="para $v manifest"
verify() { minisign -V -p "$d/key.pub" -m "$m" 2>/dev/null | grep -qxF "Trusted comment: $comment"; }

if gh release download "$v" -D "$d" -p para-manifest.json.minisig 2>/dev/null && verify; then
	echo "the draft's signature verifies ($(sed -n 1p "$d/key.pub" | awk '{print $NF}')): publishing it as it is"
elif [ -n "$bridge" ]; then
	fail "$v is a bridge release: its manifest is signed with the previous key (gh workflow run bridge.yml -f step=para -f version=$v), then make release again"
else
	rm -f "$m.minisig"
	websign sign -env .env.local -comment "$comment" -o "$m.minisig" "$m"
	verify || fail "websign's signature does not verify with $v's release/minisign.pub"
	gh release upload "$v" --clobber "$m.minisig"
fi
gh release edit "$v" --draft=false --latest
echo "published $v: https://github.com/IodeSystems/para/releases/tag/$v"
