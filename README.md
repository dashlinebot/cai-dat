# Lệnh cài bot Jeistu (Ubuntu 24.04 / 26.04)

**Tiếng Việt** · [English](README.en.md)

```bash
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/cai.sh
curl -fsSL --create-dirs -o lib/ky.sh https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/lib/ky.sh
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/cosign.pub
curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/SHA256SUMS
sha256sum -c SHA256SUMS          # và so mã băm cai.sh với sổ tay nội bộ
sudo bash cai.sh --kenh line     # zalo | web
```

Repo này không chứa bí mật. Lệnh chỉ chạy được với token của máy do chủ cấp; mọi thứ tải về sau đều kiểm chữ ký bằng `cosign.pub`.

## Thuộc hệ Jeistu

Repo công khai duy nhất của hệ, chỉ có lệnh cài một lệnh (tag `v1`, dựng lại mỗi lần phát hành bot). Mã bot (`jeistu-bot`), phần mở rộng
(`jeistu-bot-pro`) và cổng AI (`jeistu-router`) là repo riêng tư; image nằm ở kho `ghcr.io/dashlinebot`. Bảng đầy đủ: mục "Các repo của hệ"
trong README của `jeistu-bot`.
