#!/usr/bin/env bats

# Old releases and their tags are only ever removed by hand.
@test "the release workflow never deletes releases or tags" {
    run grep -nE 'release delete|--cleanup-tag|git push --delete|git tag -d' \
        "${BATS_TEST_DIRNAME}/../.github/workflows/release.yml"
    [ "${status}" -eq 1 ]
}
