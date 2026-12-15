# Android build environment for Métro Pocket. Source it in the shell that runs Android commands:
#   . scripts/android-env.sh
# It changes only the current shell (no ~/.zshrc, no global settings). Everything lives in the user's home,
# outside the iCloud-synced Desktop. See docs/ANDROID_ENV.md.
if [ "${GITHUB_ACTIONS:-}" = true ]; then
  # GitHub Actions (TASK 015-C): the workflow already set JAVA_HOME, ANDROID_HOME and METRO_POCKET_ANDROID_BUILD
  # from the runner image; only the tool folders are added to PATH.
  ANDROID_USER_HOME="${ANDROID_USER_HOME:-$HOME/.android}"
  PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
  export JAVA_HOME ANDROID_HOME ANDROID_USER_HOME METRO_POCKET_ANDROID_BUILD PATH
  return 0 2>/dev/null || exit 0
fi
JAVA_HOME="$(/usr/libexec/java_home -v 17 2>/dev/null || echo "$HOME/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home")"
ANDROID_HOME="$HOME/Library/Android/sdk"
ANDROID_USER_HOME="$HOME/.android"
METRO_POCKET_ANDROID_BUILD="$HOME/Library/Caches/metro-pocket/android"
PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export JAVA_HOME ANDROID_HOME ANDROID_USER_HOME METRO_POCKET_ANDROID_BUILD PATH
