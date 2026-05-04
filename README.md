# production_configuration_klingai_api

OpenClaw production config for installing the official `klingai_api_skill`.

This config follows the normal OpenClaw product setup flow:

- clone `feature_common`
- clone `skill_install_klingai_api`
- run OpenClaw container setup
- register and run the Kling AI API skill installer

Unlike the Kling Studio product, this setup uses Kling API keys instead of browser cookies.

## Required Inputs

- `OPENCLAW_GATEWAY_TOKEN`
- `TELEGRAM_BOT_TOKEN`
- `TELEGRAM_USER_ID`
- `GITHUB_TOKEN`
- `FEATURE_COMMON_GITHUB_TOKEN`
- `KLING_ACCESS_KEY_ID`
- `KLING_SECRET_ACCESS_KEY`

Aliases:

- `KLING_API_KEY` -> `KLING_ACCESS_KEY_ID`
- `KLING_SECRET_KEY` or `KLING_API_SECRET` -> `KLING_SECRET_ACCESS_KEY`

`KLING_API_KEY='access:secret'` is also accepted for simple renderers that only provide one API-key field.

Optional:

- `KLING_API_BASE`
- `SKILL_INSTALL_REPO_URL=https://github.com/puboc/skill_install_klingai_api.git`
- `SKILL_INSTALL_REPO_REF=main`
- `SKILL_INSTALL_REPO_DIR=/opt/skill_install_klingai_api`
- `KLINGAI_SKILL_REPO_URL=https://github.com/puboc/klingai_api_skill.git`
- `KLINGAI_SKILL_REPO_REF=main`

## Notes

The installer handles:

- installing `klingai_api_skill` into `/data/.openclaw/skills/klingai_api_skill` inside the OpenClaw container
- linking it at `/data/.openclaw/workspace/skills/klingai_api_skill`
- creating the convenience alias `/data/.openclaw/workspace/skills/klingai`
- importing the Kling API Access Key and Secret Key into the container credentials store

The production setup forces these container paths during install:

- `OPENCLAW_HOME=/data/.openclaw`
- `SKILLS_DIR=/data/.openclaw/skills`
- `WORKSPACE_DIR=/data/.openclaw/workspace`

Setup fails if `klingai_api_skill/SKILL.md`, the workspace links, or the Kling credentials file are missing after installer completion.
