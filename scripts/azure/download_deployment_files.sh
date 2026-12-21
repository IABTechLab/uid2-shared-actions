#!/usr/bin/env bash
set -ex

# Downloads the deployment files of a uid2-operator release, so integ and prod E2E deploy what partners deploy
# and attest with the enclave ID registered for that release.

if [ -z "${IMAGE_VERSION}" ]; then
  echo "IMAGE_VERSION can not be empty"
  exit 1
fi

if [ -z "${FLAVOUR}" ]; then
  echo "FLAVOUR can not be empty"
  exit 1
fi

if [ -z "${OUTPUT_DIR}" ]; then
  echo "OUTPUT_DIR can not be empty"
  exit 1
fi

# Image tags are <release version>-azure-cc; release tags are v<release version>.
VERSION="${IMAGE_VERSION%-azure-cc}"
if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]]; then
  echo "Integ and prod E2E need a released operator image version, got IMAGE_VERSION=${IMAGE_VERSION}"
  exit 1
fi

ASSET="${FLAVOUR}-deployment-files-${VERSION}.zip"
mkdir -p "${OUTPUT_DIR}"
gh release download "v${VERSION}" --repo IABTechLab/uid2-operator --pattern "${ASSET}" --dir "${OUTPUT_DIR}"
unzip -o "${OUTPUT_DIR}/${ASSET}" -d "${OUTPUT_DIR}"
