#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FEATURE_COMMON_REPO_URL="${FEATURE_COMMON_REPO_URL:-https://github.com/puboc/feature_common.git}"
FEATURE_COMMON_REPO_REF="${FEATURE_COMMON_REPO_REF:-main}"
FEATURE_COMMON_DIR="${FEATURE_COMMON_DIR:-/opt/feature_common}"
FEATURE_COMMON_GITHUB_TOKEN="${FEATURE_COMMON_GITHUB_TOKEN:-${GITHUB_TOKEN:-}}"
SKILL_GITHUB_TOKEN="${SKILL_GITHUB_TOKEN:-${FEATURE_COMMON_GITHUB_TOKEN}}"
SKILL_INSTALL_REPO_URL="${SKILL_INSTALL_REPO_URL:-https://github.com/puboc/skill_install_klingai_api.git}"
SKILL_INSTALL_REPO_REF="${SKILL_INSTALL_REPO_REF:-main}"
SKILL_INSTALL_REPO_DIR="${SKILL_INSTALL_REPO_DIR:-/opt/skill_install_klingai_api}"
SKILL_INSTALL_SCRIPT_RELATIVE="${SKILL_INSTALL_SCRIPT_RELATIVE:-scripts/install-klingai-api-skill.sh}"
KLINGAI_SKILL_REPO_URL="${KLINGAI_SKILL_REPO_URL:-https://github.com/puboc/klingai_api_skill.git}"
KLINGAI_SKILL_REPO_REF="${KLINGAI_SKILL_REPO_REF:-main}"

require_file() {
  local path="$1"
  if [[ ! -f "${path}" ]]; then
    echo "Missing required file: ${path}" >&2
    exit 1
  fi
}

require_var() {
  local name="$1"
  if [[ -z "${!name:-}" ]]; then
    echo "Missing required environment variable: ${name}" >&2
    exit 1
  fi
}

build_clone_url() {
  local url="$1"
  local token="${2:-${FEATURE_COMMON_GITHUB_TOKEN}}"
  case "${url}" in
    https://github.com/*)
      if [[ -n "${token}" ]]; then
        printf 'https://x-access-token:%s@github.com/%s' "${token}" "${url#https://github.com/}"
      else
        printf '%s' "${url}"
      fi
      ;;
    *)
      printf '%s' "${url}"
      ;;
  esac
}

is_placeholder_value() {
  case "${1:-}" in
    ""|"null"|"undefined"|"klingApiKey"|"klingAccessKeyId"|"klingSecretKey"|"klingApiSecret"|"klingSecretAccessKey"|"klingApiBase")
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

normalize_kling_credentials() {
  local access_key api_key secret_key secret_alias api_secret

  access_key="${KLING_ACCESS_KEY_ID:-}"
  api_key="${KLING_API_KEY:-}"
  secret_key="${KLING_SECRET_ACCESS_KEY:-}"
  secret_alias="${KLING_SECRET_KEY:-}"
  api_secret="${KLING_API_SECRET:-}"

  if is_placeholder_value "${access_key}"; then access_key=""; fi
  if is_placeholder_value "${api_key}"; then api_key=""; fi
  if is_placeholder_value "${secret_key}"; then secret_key=""; fi
  if is_placeholder_value "${secret_alias}"; then secret_alias=""; fi
  if is_placeholder_value "${api_secret}"; then api_secret=""; fi

  KLING_ACCESS_KEY_ID="${access_key:-${api_key}}"
  KLING_SECRET_ACCESS_KEY="${secret_key:-${secret_alias:-${api_secret}}}"

  if is_placeholder_value "${KLING_API_BASE:-}"; then
    KLING_API_BASE=""
  fi

  if [[ -z "${KLING_SECRET_ACCESS_KEY}" && "${KLING_ACCESS_KEY_ID}" == *:* ]]; then
    KLING_SECRET_ACCESS_KEY="${KLING_ACCESS_KEY_ID#*:}"
    KLING_ACCESS_KEY_ID="${KLING_ACCESS_KEY_ID%%:*}"
  fi

  export KLING_ACCESS_KEY_ID
  export KLING_SECRET_ACCESS_KEY
  export KLING_API_BASE
}

normalize_kling_credentials

require_var FEATURE_COMMON_GITHUB_TOKEN
require_var KLING_ACCESS_KEY_ID
require_var KLING_SECRET_ACCESS_KEY

AGENTS_TEMPLATE="${AGENTS_TEMPLATE:-${SCRIPT_DIR}/templates/AGENTS.md}"
require_file "${AGENTS_TEMPLATE}"

feature_clone_url="$(build_clone_url "${FEATURE_COMMON_REPO_URL}")"
skill_clone_url="$(build_clone_url "${SKILL_INSTALL_REPO_URL}" "${SKILL_GITHUB_TOKEN}")"

rm -rf "${FEATURE_COMMON_DIR}"
git clone "${feature_clone_url}" "${FEATURE_COMMON_DIR}"

if ! git -C "${FEATURE_COMMON_DIR}" checkout "${FEATURE_COMMON_REPO_REF}"; then
  echo "Checkout failed for feature_common ref: ${FEATURE_COMMON_REPO_REF}" >&2
  git -C "${FEATURE_COMMON_DIR}" branch -a >&2 || true
  exit 1
fi

rm -rf "${SKILL_INSTALL_REPO_DIR}"
if ! git clone "${skill_clone_url}" "${SKILL_INSTALL_REPO_DIR}"; then
  echo "Failed to fetch skill_install_klingai_api from GitHub: ${SKILL_INSTALL_REPO_URL}" >&2
  exit 1
fi
if ! git -C "${SKILL_INSTALL_REPO_DIR}" checkout "${SKILL_INSTALL_REPO_REF}"; then
  echo "Checkout failed for skill_install_klingai_api ref: ${SKILL_INSTALL_REPO_REF}" >&2
  git -C "${SKILL_INSTALL_REPO_DIR}" branch -a >&2 || true
  exit 1
fi

INSTALL_SKILL_SCRIPT_TEMPLATE="${SKILL_INSTALL_REPO_DIR}/${SKILL_INSTALL_SCRIPT_RELATIVE}"
require_file "${INSTALL_SKILL_SCRIPT_TEMPLATE}"
KLING_OPENCLAW_HOME="${KLING_OPENCLAW_HOME:-/data/.openclaw}"
KLING_WORKSPACE_DIR="${KLING_WORKSPACE_DIR:-${KLING_OPENCLAW_HOME}/workspace}"
KLING_SKILLS_DIR="${KLING_SKILLS_DIR:-${KLING_OPENCLAW_HOME}/skills}"
KLING_WORKSPACE_SKILLS_DIR="${KLING_WORKSPACE_SKILLS_DIR:-${KLING_WORKSPACE_DIR}/skills}"
export OPENCLAW_HOME="${KLING_OPENCLAW_HOME}"
export WORKSPACE_DIR="${KLING_WORKSPACE_DIR}"
export SKILLS_DIR="${KLING_SKILLS_DIR}"
export WORKSPACE_SKILLS_DIR="${KLING_WORKSPACE_SKILLS_DIR}"

install_kling_skill_in_openclaw() {
  local -a docker_env
  docker_env=(
    -e OPENCLAW_HOME="${KLING_OPENCLAW_HOME}"
    -e WORKSPACE_DIR="${KLING_WORKSPACE_DIR}"
    -e SKILLS_DIR="${KLING_SKILLS_DIR}"
    -e WORKSPACE_SKILLS_DIR="${KLING_WORKSPACE_SKILLS_DIR}"
    -e REPO_URL="${KLINGAI_SKILL_REPO_URL}"
    -e REPO_REF="${KLINGAI_SKILL_REPO_REF}"
    -e KLING_ACCESS_KEY_ID="${KLING_ACCESS_KEY_ID}"
    -e KLING_SECRET_ACCESS_KEY="${KLING_SECRET_ACCESS_KEY}"
    -e KLING_API_BASE="${KLING_API_BASE:-}"
    -e GITHUB_TOKEN="${GITHUB_TOKEN:-${FEATURE_COMMON_GITHUB_TOKEN}}"
    -e SKILL_GITHUB_TOKEN="${SKILL_GITHUB_TOKEN}"
  )

  docker exec -i "${docker_env[@]}" openclaw bash -s < "${INSTALL_SKILL_SCRIPT_TEMPLATE}"
}

# shellcheck disable=SC1091
source "${FEATURE_COMMON_DIR}/lib/api.sh"

fc::init_runtime_context
fc::register_agents_template "${AGENTS_TEMPLATE}"
fc::register_product_skill_script "${INSTALL_SKILL_SCRIPT_TEMPLATE}"

fc::prepare_host
fc::write_runtime_env
fc::install_state_patch
fc::run_openclaw_container
fc::find_openclaw_config
fc::configure_telegram_channel
fc::ensure_openclaw_config_permissions "initial"
fc::ensure_state_patch_ready "initial"
fc::post_openclaw_state 1
fc::run_runtime_defaults_pass "pass1"
fc::install_workspace_guide
fc::restart_openclaw "after-workspace-guide"
fc::sleep_step "sleep-after-openclaw-restart" 10
fc::ensure_state_patch_ready "second"
fc::run_runtime_defaults_pass "pass2"
fc::run_step "install-product-skill" install_kling_skill_in_openclaw
fc::run_step "verify-klingai-api-skill" docker exec openclaw test -f "${KLING_SKILLS_DIR}/klingai_api_skill/SKILL.md"
fc::run_step "verify-klingai-api-workspace-link" docker exec openclaw test -f "${KLING_WORKSPACE_SKILLS_DIR}/klingai_api_skill/SKILL.md"
fc::run_step "verify-klingai-api-workspace-alias" docker exec openclaw test -f "${KLING_WORKSPACE_SKILLS_DIR}/klingai/SKILL.md"
fc::run_step "verify-klingai-api-credentials" docker exec openclaw sh -lc 'test -f "${HOME:-/root}/.config/kling/.credentials"'
fc::install_control_plane
fc::run_runtime_defaults_pass "pass3"
fc::ensure_support_patch
fc::post_openclaw_state 2
fc::write_provision_success
log_info "Kling AI API OpenClaw setup completed successfully"
