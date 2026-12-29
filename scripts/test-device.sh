#!/usr/bin/env bash
# Runs the real app on one device: test-device.sh DEVICE
# It saves pictures of the screens in the folder "pictures", except on Android.
set -uo pipefail
cd "$(dirname "$0")/.."
device=$1
mkdir -p pictures
pictures=$PWD/pictures
if [ "${OS:-}" = Windows_NT ]; then pictures=$(cygpath -m "$pictures"); fi

run=(flutter test -d "$device")
tests=(platform flow tour)
case $device in
  linux)
    tests+=(finder)
    # The secure storage needs an open keyring.
    run=(xvfb-run -a -s "-screen 0 1400x1000x24" dbus-run-session --
      bash -c 'echo -n test | gnome-keyring-daemon --unlock --components=secrets >/dev/null; exec "$@"' --
      "${run[@]}")
    ;;
  emulator-*) pictures= ;;
esac

cd app
failed=0
for test in "${tests[@]}"; do
  echo "== $test"
  "${run[@]}" "integration_test/${test}_test.dart" \
    ${pictures:+--dart-define=pictures="$pictures"} || failed=1
done
exit $failed
