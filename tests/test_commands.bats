#!/usr/bin/env bats

# bats file_tags=commands

# Tests commands on a new extension.

setup_file() {
  export DDEV_NONINTERACTIVE=true
  export DDEV_NO_INSTRUMENTATION=true

  mkdir -p ~/tmp/civicrm
  TMP_DIR="$(mktemp -d ~/tmp/ddev-XXXXXX)"
  export TMP_DIR
  cd "$TMP_DIR" || exit 1

  PROJECT_NAME="ddev-civicrm-contrib-$(openssl rand -hex 2)"
  export PROJECT_NAME

  # Set up project folder.
  git init "$PROJECT_NAME"
  cd "$PROJECT_NAME" || exit 1
  ddev config --project-type=php --docroot=web
  ddev add-on get "$BATS_TEST_DIRNAME/.."
  ddev restart -y
  # Reuse last downloads.
  cp -Rp ~/tmp/civicrm/. .ddev/civicrm/
  ddev civi-setup
  rm -rf ~/tmp/civicrm/vendor
  cp -Rp .ddev/civicrm/vendor .ddev/civicrm/civicrm-*.tar.gz ~/tmp/civicrm/

  # Generate extension skeleton with civix.
  ddev civix generate:module my_extension --author="Your Name" --email="you@example.com" --enable=no
  cp -r my_extension/. . && rm -r my_extension

  # Symlink and enable it.
  ddev civi-symlink
  ddev cv ext:enable my_extension
}

teardown_file() {
  if [ -n "${TMP_DIR:-}" ]; then
    ddev delete -Oy "$PROJECT_NAME"
    rm -rf "$TMP_DIR"
  fi
}

setup() {
  BATS_LIB_PATH="${BATS_LIB_PATH:-}:$(brew --prefix 2>/dev/null || true)/lib:/usr/lib/bats"
  export BATS_LIB_PATH

  bats_load_library bats-support
  bats_load_library bats-assert
}

teardown() {
  rm -f invalid.php valid.php
}

# bats test_tags=commands:civilint
@test "civilint" {
  # By default only files added to git are checked.
  git add .

  run ddev civilint
  assert_success
  assert_output --partial "my_extension.php"
  assert_output --partial "No coding-standard violations."

  echo '<?php if( true ){}' > invalid.php
  run ddev civilint invalid.php
  assert_failure
  assert_output --partial "invalid.php"
}

# bats test_tags=commands:civistrings
@test "civistrings" {
  echo '<?php ts("Hello");' > valid.php
  run ddev civistrings -N valid.php
  assert_success
  assert_output --partial 'msgid "Hello"'
}

# bats test_tags=commands:coworker
@test "coworker" {
  run ddev coworker list
  assert_success
  assert_line --regexp "^ +run "
}

# bats test_tags=commands:phpcompatibility
@test "phpcompatibility" {
  run ddev phpcompatibility
  assert_success
  assert_output --partial "No compatibility problems"

  echo '<?php each($array);' > invalid.php
  run ddev phpcompatibility
  assert_failure
  assert_output --partial "invalid.php"
}

# bats test_tags=commands:phpstan
@test "phpstan" {
  run ddev phpstan
  assert_success
  assert_output --partial "No errors"

  echo '<?php missing_function();' > invalid.php
  run ddev phpstan
  assert_failure
  assert_output --partial "invalid.php"
}

# bats test_tags=commands:phpunit
@test "phpunit" {
  ddev civix generate:test --template=headless CRM_MyExtension_ExampleTest
  run ddev phpunit
  assert_success
  assert_output --partial "OK ("
}
