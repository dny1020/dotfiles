#!/usr/bin/env bash
# Selección compartida por el instalador y sus pruebas; no modifica el sistema.
select_environment() {
  local kernel="$1" repo_dir="$2"
  if [[ "${kernel,,}" != *microsoft* && "${kernel,,}" != *wsl* ]]; then
    echo "ERROR: esta rama es solo para WSL. En Debian nativo usa git switch debian_nativo." >&2
    return 1
  fi

  PACKAGE_LISTS=("$repo_dir/packages.txt")
  STOW_PACKAGES=(nvim zsh tmux herdr llama tealdeer claude codex scripts)
  if [[ "${3:-false}" == true ]]; then
    PACKAGE_LISTS+=("$repo_dir/packages_extras.txt")
  fi
}
