# .zshenv is sourced by EVERY zsh invocation — login, interactive, scripts, and
# the non-interactive shells tools spawn. PATH/JAVA_HOME live here (not .zshrc) so
# they are present everywhere, including `npm run verify`'s Firebase emulators.

# openjdk@21 — brew installs it keg-only (not symlinked onto PATH), so point at it
# explicitly. The Firebase emulators need a JVM.
export JAVA_HOME="/opt/homebrew/opt/openjdk@21"
export PATH="$JAVA_HOME/bin:$PATH"
