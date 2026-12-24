#!/usr/bin/env bats
# Builds the real DEB as the current user and checks who owns what is inside.

setup() {
    REPO="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
    WORK="$(mktemp -d)"
}

teardown() {
    cd /
    rm -rf "${WORK}"
}

@test "every file in the DEB is owned by root, whoever builds it" {
    command -v dpkg-deb >/dev/null || skip "dpkg-deb is not installed"
    if [ "$(id -u)" -eq 0 ]; then skip "building as root cannot show the fault"; fi

    cp -R "${REPO}" "${WORK}/cap"
    rm -f "${WORK}"/cap/*.deb
    cd "${WORK}/cap"
    TMPDIR="${WORK}" CAP5DEVHOME="${WORK}/cap" run ./build-cap5.sh official deb
    [ "$status" -eq 0 ]

    dpkg-deb -c "${WORK}"/cap/cap-*.deb > "${WORK}/list"
    grep -q '/opt/cap5/libexec/sh/cfunc' "${WORK}/list"
    run awk '$2 != "root/root"' "${WORK}/list"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}
