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

# Install a package the way versions before 5.0.4 were built, then upgrade it.
# Real ownership needs root, so this uses sudo with a private dpkg root.
@test "upgrading an old DEB leaves nothing under /opt/cap5 to its old owner" {
    if [ "$(uname)" != Linux ]; then skip "needs a real Linux dpkg"; fi
    if [ "$(id -u)" -eq 0 ]; then skip "building as root cannot show the fault"; fi
    if ! sudo -n true 2>/dev/null; then skip "needs sudo without a password"; fi

    cp -R "${REPO}" "${WORK}/cap"
    rm -f "${WORK}"/cap/*.deb
    cd "${WORK}/cap"
    awk '/^Version:/{print "Version: 5.0.5-1"; next} 1' debian/DEBIAN/control > "${WORK}/control"
    cp "${WORK}/control" debian/DEBIAN/control
    TMPDIR="${WORK}" CAP5DEVHOME="${WORK}/cap" ./build-cap5.sh official deb
    mv cap-*.deb "${WORK}/new.deb"

    dpkg-deb -R "${WORK}/new.deb" "${WORK}/old"
    rm "${WORK}/old/DEBIAN/postinst"
    awk '/^Version:/{print "Version: 5.0.3-1"; next} 1' "${WORK}/control" > "${WORK}/old/DEBIAN/control"
    dpkg-deb -b "${WORK}/old" "${WORK}/old.deb"

    root="${WORK}/root"
    mkdir -p "${root}/var/lib/dpkg/updates" "${root}/var/lib/dpkg/info"
    touch "${root}/var/lib/dpkg/status" "${root}/var/lib/dpkg/available"
    install_deb() {
        sudo -n dpkg --root="${root}" --force-script-chrootless --force-depends -i "$1" 2>&1
    }
    not_root() { sudo -n find "${root}/opt/cap5" ! -user root; }

    install_deb "${WORK}/old.deb"
    [ -n "$(not_root)" ]
    echo planted > "${root}/opt/cap5/src/pdsh/GNUmakefile"

    run install_deb "${WORK}/new.deb"
    left=$(not_root)
    sudo -n chown -R "$(id -u)" "${root}"    # so teardown can remove it
    [ "$status" -eq 0 ]
    [ -z "${left}" ]
    [[ "$output" == *"not from this package"*"src/pdsh/GNUmakefile"* ]]
}
