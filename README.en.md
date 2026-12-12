# Jeistu bot installer (Ubuntu 24.04 / 26.04)

[Tiếng Việt](README.md) · **English**

```bash
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/cai.sh
curl -fsSL --create-dirs -o lib/ky.sh https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/lib/ky.sh
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/cosign.pub
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/SHA256SUMS
sha256sum -c SHA256SUMS          # and compare the cai.sh hash with the internal handbook
sudo bash cai.sh --kenh line     # zalo | web
```

This repo holds no secrets. The command only works with the machine tokens issued by the owner; everything downloaded afterwards is signature-checked with `cosign.pub`.

## Part of the Jeistu system

The system's only public repo, holding just the one-command installer (tag `v1`, rebuilt on every bot release). The bot code (`jeistu-bot`), the add-on
(`jeistu-bot-pro`) and the AI gateway (`jeistu-router`) are private repos; images live in the `ghcr.io/dashlinebot` registry. Full table: the
"Repositories" section of the `jeistu-bot` README.
