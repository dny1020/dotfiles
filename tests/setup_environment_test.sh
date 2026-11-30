#!/usr/bin/env bash
set -euo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$repo_dir/setup_environment.sh"

for kernel in '6.6.87.2-microsoft-standard-WSL2' '4.4.0-Microsoft'; do
  select_environment "$kernel" "$repo_dir"
  [[ ${#PACKAGE_LISTS[@]} == 1 ]]
  for pkg in nvim zsh claude scripts llama; do
    [[ " ${STOW_PACKAGES[*]} " == *" $pkg "* ]]
  done
  for pkg in "${STOW_PACKAGES[@]}"; do
    [[ -d "$repo_dir/$pkg" ]]
  done
  select_environment "$kernel" "$repo_dir" true
  [[ " ${PACKAGE_LISTS[*]} " == *"$repo_dir/packages_extras.txt"* ]]
done

if select_environment '6.12.0-amd64' "$repo_dir" 2>/dev/null; then
  echo 'ERROR: permitió instalar fuera de WSL' >&2
  exit 1
fi
if grep -Eq '^(texlive.*|gdb|valgrind|php-cli|ansible|awscli|docker.*|terraform)$' "$repo_dir/packages.txt"; then
  echo 'ERROR: paquetes pesados/extras en la base' >&2
  exit 1
fi
for pkg in build-essential cmake curl jq xclip; do
  grep -qxF "$pkg" "$repo_dir/packages.txt"
done
echo 'OK: solo WSL, base con llama.cpp y extras opcionales'
