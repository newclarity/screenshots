#!/usr/bin/env bash
# Publish a file to screenshots.newclarity.net and print its URL.
# Usage: bin/upload.sh FILE [NAME]
set -u

BASE_URL="https://screenshots.newclarity.net"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

url_encode() {
  perl -e '$_ = shift; s{([^A-Za-z0-9._~/-])}{sprintf("%%%02X", ord($1))}ge;
    print' -- "$1"
}

check_name() {
  local name="$1"
  case "/${name}/" in
    *//*|*/./*|*/../*) fail "bad name: ${name}" ;;
    */.*|/bin/*) fail "reserved name: ${name}" ;;
  esac
  case "${name}" in
    CNAME|README.md|index.html) fail "reserved name: ${name}" ;;
  esac
}

publish() {
  local name="$1"
  git add -- ":(literal)${name}" \
    || fail "git add failed"
  git commit --quiet -m "Add ${name}" -- ":(literal)${name}" \
    || fail "git commit failed"
  git checkout --quiet main \
    || fail "could not switch to main"
  if ! git merge --quiet --ff-only dev; then
    git checkout --quiet dev
    fail "main has commits that dev lacks; merge main into dev first"
  fi
  git checkout --quiet dev \
    || fail "could not switch back to dev"
  git push --quiet origin dev main \
    || fail "committed locally, but the push failed"
}

main() {
  local file name repo branch dir
  [ $# -ge 1 ] && [ $# -le 2 ] || fail "usage: upload.sh FILE [NAME]"
  file="$1"
  [ -f "${file}" ] || fail "no such file: ${file}"
  name="${2:-$(basename -- "${file}")}"
  check_name "${name}"

  dir="$(cd "$(dirname -- "${file}")" && pwd)" || fail "cannot read ${file}"
  file="${dir}/$(basename -- "${file}")"
  repo="$(cd "$(dirname -- "$0")/.." && pwd)" || fail "cannot find the repo"
  cd "${repo}" || fail "cannot enter ${repo}"

  branch="$(git symbolic-ref --short HEAD)" || fail "not on a branch"
  [ "${branch}" = "dev" ] || fail "switch to dev first (on ${branch})"
  [ ! -e "${name}" ] || fail "${name} already exists"

  mkdir -p -- "$(dirname -- "${name}")" || fail "mkdir failed"
  cp -- "${file}" "${name}" || fail "copy failed"
  publish "${name}"
  echo "${BASE_URL}/$(url_encode "${name}")"
}

main "$@"
