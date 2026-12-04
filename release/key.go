// Package release holds what every para build needs to install a release:
// the minisign public key that release manifests are signed with, and where
// the newest manifest is.
package release

import _ "embed"

// PublicKey is the minisign public key file (one key line, or several during
// a rotation). The key is dun's (ID 0B8E69E68561D609, in Carl's 1Password,
// signing through websign), shared by decision (2026-11-10) with raglit and
// corrallm: para's manifests name para in their product field and their
// signed trusted comment, so another product's manifest never verifies as
// para. It was 2CC27A171DE03D42 until v0.6.2, the bridge: signed with that
// key, so the installs before it take it, and embedding this one.
//
//go:embed minisign.pub
var PublicKey string

// ManifestURL is the newest release's manifest; its signature is beside it,
// ManifestURL + ".minisig".
const ManifestURL = "https://github.com/IodeSystems/para/releases/latest/download/para-manifest.json"
