#!/usr/bin/env bash
# ============================================================================================================
#  G123: LỆNH CÀI DUY NHẤT cho bot Jeistu (LINE / Zalo / Web) trên Ubuntu 24.04 / 26.04 sạch. Chỉ chủ / IT của công ty dùng.
#
#     curl -fsSLO https://raw.githubusercontent.com/dashlinebot/cai-dat/v1/cai.sh     # tải về (repo công khai, không bí mật)
#     sha256sum cai.sh                                                               # so với mã băm trong sổ tay nội bộ
#     sudo bash cai.sh                                                               # KHÔNG pipe thẳng vào bash
#
#  Tuỳ chọn:  --check            chỉ kiểm máy, không đổi gì
#             --kenh line|zalo|web   (không có thì hỏi một câu)
#             --them <tên>       thêm một bản cài nữa trên máy đã có (vd kênh khác)
#             --khoi-phuc <tệp> --khoa <tệp khoá age>   cài máy mới TỪ BẢN SAO LƯU ngoài máy (.tar.age): đúng bản bot ghi trong bản,
#                                router khôi phục trước khi khởi tạo, rồi bot + OpenViking (docs/RESTORE.md). Bản không có router
#                                (hoặc router mã hoá bằng khoá của máy cũ): thêm --router <bản router .tar.gz.age> --khoa-router <khoa.txt>
#                                Bản cài thứ hai (vd Web) từ bản sao lưu của chính nó: --them <tên> --kenh <kênh> --khoi-phuc … --khoa …
#             --phien-ban X.Y.Z  cài đúng bản này (mặc định: bản mới nhất)
#             --tri-nho co|khong bật / tắt trí nhớ dài hạn (~1,5 GB RAM); không có thì hỏi ở terminal, khuyên theo RAM của máy
#  Hỏi DUY NHẤT (ẩn chữ, từ bàn phím): token đọc mã (GitHub fine-grained, Contents: Read) + token đọc image (classic,
#  read:packages). Cất /etc/jeistu/*-token (root 0600). Mọi lựa chọn khác (model, lịch, cách cập nhật…) ở trang thiết lập.
#  Chạy lại = làm tiếp (mỗi chặng tự biết đã xong chưa; trạng thái /var/lib/jeistu/trang-thai.json). Nhật ký /var/log/jeistu-cai.log.
#  Cuối cùng chỉ in MỘT đường link thiết lập (dùng một lần, 24 giờ).
# ============================================================================================================
# Cả tệp bọc trong main(), gọi ở dòng cuối: tải dở giữa chừng thì bash không chạy nửa script.
main() {
set -euo pipefail
export LC_ALL=C.UTF-8 LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive
local HERE; HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Lệnh dưới user dịch vụ giữ thư mục hiện tại (thường là /root của người cài): về "/" để không đọc nhầm tệp ở đó.
cd /

# ---------- hằng ----------
ORG="${JEISTU_ORG:-dashlinebot}"
KHO_MAC_DINH="ghcr.io/$ORG"
REPO_BOT="${JEISTU_REPO_BOT:-https://github.com/$ORG/jeistu-bot.git}"
REPO_ADDON="${JEISTU_REPO_ADDON:-https://github.com/$ORG/jeistu-bot-pro.git}"
SVC_USER="${JEISTU_SVC_USER:-jeistu}"
ETC=/etc/jeistu
STATE=/var/lib/jeistu
LIBDIR=/usr/local/lib/jeistu
LOGF=/var/log/jeistu-cai.log
TT="$STATE/trang-thai.json"
CHANG="kiem nen ky ma tro-ly router bot tuong-lua xong"
KP_DIR="$STATE/khoi-phuc-cli"
# G127: thư mục lớn dần (image Docker — kho containerd với Docker ≥ 29 —, dữ liệu + sao lưu bot dưới /home của user dịch vụ).
THU_MUC_NANG="/var/lib/docker /var/lib/containerd /home"

# Mã băm ghim (dung-cai-dat.sh thay hai chữ giữ chỗ khi dựng repo cai-dat). Còn chữ giữ chỗ = bản chép từ repo mã (máy thử): chỉ
# chạy khi JEISTU_CAI_THU=1.
GHIM_KY_SH="c978b1ea67bfd62535d35f55ab8e08f2cef26865cef8242b3e3c7fb6a6f5cd58"
GHIM_COSIGN_PUB="d400003ead61da0f8701221df3cd76c22b3448e42aa3177f235559e0896ec019"
ghim() {   # ghim <tệp> <sha256 ghim> <tên>
  local got; got="$(sha256sum "$1" 2>/dev/null | cut -d' ' -f1)"
  case "$2" in @*@) [ "${JEISTU_CAI_THU:-}" = 1 ] || dung "bản cai.sh này chưa ghim mã băm (lấy cai.sh từ repo cai-dat)"; return 0 ;; esac
  [ -n "$got" ] && [ "$got" = "$2" ] || dung "$3 SAI mã băm so với bản ghim trong cai.sh — không chạy (tải lại từ repo cai-dat, so sổ tay)"
}

# ---------- tham số ----------
local CHECK=0 KENH="" THEM="" KHOI_PHUC="" PB="" KP_KHOA="" KP_ROUTER="" KP_KHOA_ROUTER="" KP_BK="" TRI_NHO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1; shift ;;
    --kenh) KENH="${2:?--kenh line|zalo|web}"; shift 2 ;;
    --them) THEM="${2:?--them <tên>}"; shift 2 ;;
    --khoi-phuc) KHOI_PHUC="${2:?--khoi-phuc <tệp>}"; shift 2 ;;
    --khoa) KP_KHOA="${2:?--khoa <tệp khoá age>}"; shift 2 ;;
    --router) KP_ROUTER="${2:?}"; shift 2 ;;
    --khoa-router) KP_KHOA_ROUTER="${2:?}"; shift 2 ;;
    --phien-ban) PB="${2:?}"; shift 2 ;;
    --tri-nho) TRI_NHO="${2:?--tri-nho co|khong}"; case "$TRI_NHO" in co|khong) ;; *) echo "--tri-nho chỉ nhận co / khong" >&2; return 2 ;; esac; shift 2 ;;
    -h|--help) sed -n '2,/^# =\{20,\}$/p' "$0" | sed 's/^# \{0,1\}//'; return 0 ;;
    *) echo "tham số lạ: $1 (xem --help)" >&2; return 2 ;;
  esac
done

# ---------- in / log ----------
xanh() { printf '\033[32m[OK]\033[0m %s\n' "$*"; }
vang() { printf '\033[33m[!]\033[0m %s\n' "$*"; }
buoc() { printf '\n\033[36m==> %s\033[0m\n' "$*"; }
dung() { printf '\n\033[31m[DỪNG]\033[0m %s\n' "$*" >&2; printf '%s [DỪNG] %s\n' "$(date '+%F %T')" "$*" >> "$LOGF" 2>/dev/null; exit 1; }

[ "$(id -u)" = 0 ] || dung "chạy bằng sudo: sudo bash cai.sh"
install -d -m 750 "$STATE"; install -d -m 755 "$ETC"; touch "$LOGF"; chmod 600 "$LOGF"
exec > >(tee -a "$LOGF") 2>&1
printf '\n===== %s cai.sh %s =====\n' "$(date '+%F %T')" "$*"

da_xong() { [ -s "$TT" ] && jq -e --arg c "$1" '.xong | index($c) != null' "$TT" >/dev/null 2>&1; }
danh_dau() {
  local tmp; tmp="$(mktemp "$TT.XXXXXX")"
  if [ -s "$TT" ]; then jq --arg c "$1" '.xong = ((.xong // []) + [$c] | unique) | .luc = (now | todate)' "$TT" > "$tmp"
  else jq -n --arg c "$1" '{xong: [$c], luc: (now | todate)}' > "$tmp"; fi
  mv -f "$tmp" "$TT"
}
tien_do() { local n=0 c; for c in $CHANG; do da_xong "$c" && n=$((n + 1)); done; printf '%s/%s' "$n" "$(wc -w <<< "$CHANG" | tr -d ' ')"; }

# ============================================================================================================
# Chặng 1: kiểm máy (chỉ đọc). Lỗi nào cũng một câu tiếng Việt + cách sửa.
# ============================================================================================================
# G127: đo chỗ trống theo Ổ CHỨA từng thư mục nặng, không chỉ "/". Máy có ổ dữ liệu riêng gắn (bind) vào các thư mục này thì đo ổ
# đó; ổ hệ thống khi ấy chỉ cần CAN_GOC_GB (gói hệ thống, Docker, bản chép mã root — ĐÃ TỰ QUYẾT 5 GB).
CAN_GOC_GB=5
o_chua() {   # o_chua <thư mục>: "<nguồn> <điểm gắn> <GB trống>" của ổ chứa thư mục (chưa có thì thư mục cha gần nhất)
  local p="$1"
  while [ ! -e "$p" ] && [ "$p" != / ]; do p="$(dirname "$p")"; done
  # df căn cột bằng nhiều dấu cách (vd "/dev/sda1      /            11G"): tách bằng awk, chỉ bỏ chữ G ở cột chỗ trống.
  df -BG --output=source,target,avail "$p" 2>/dev/null | awk 'NR > 1 {d = $1; t = $2; a = $3} END {sub(/G$/, "", a); if (d != "") print d, t, a}'
}
kiem_dia() {   # kiem_dia <GB cần cho thư mục nặng>: in một dòng cho mỗi ổ, trả 1 nếu thiếu chỗ
  local can="$1" loi=0 d src="" tgt="" av="" ds="" rieng=0 bang="" g_src="" g_tgt="" g_av=""
  read -r g_src g_tgt g_av < <(o_chua /) || true
  for d in $THU_MUC_NANG; do
    src="" tgt="" av=""
    read -r src tgt av < <(o_chua "$d") || true
    [[ "$av" =~ ^[0-9]+$ ]] || { vang "không đo được chỗ trống của ổ chứa $d"; loi=1; continue; }
    [ "$src" = "$g_src" ] || rieng=1
    bang+="$src $av $d"$'\n'
  done
  # Gộp theo ổ: các thư mục cùng một ổ dùng chung chỗ trống → một dòng, kể đủ thư mục.
  while read -r src av ds; do
    [ -n "$src" ] || continue
    if [ "$av" -ge "$can" ]; then xanh "ổ $src (chứa $ds) trống ${av} GB"
    elif [ "$src" = "$g_src" ]; then
      vang "ổ hệ thống $src (chứa $ds) còn ${av} GB: cần ít nhất ${can} GB trống. Nhờ IT nới ổ hệ thống; hoặc nếu máy có thêm ổ dữ liệu riêng thì dời các thư mục này sang ổ đó TRƯỚC khi cài (sổ tay vận hành docs/OPERATIONS.md, mục 15 \"Máy có ổ dữ liệu riêng\")"; loi=1
    else
      vang "ổ $src (chứa $ds) còn ${av} GB: cần ít nhất ${can} GB trống. Nhờ IT nới ổ này (sổ tay vận hành docs/OPERATIONS.md, mục 15 \"Máy có ổ dữ liệu riêng\")"; loi=1
    fi
  done < <(printf '%s' "$bang" | awk '!($1 in a) {o[++n] = $1; v[$1] = $2; a[$1] = $3; next} {a[$1] = a[$1] ", " $3}
                                     END {for (i = 1; i <= n; i++) print o[i], v[o[i]], a[o[i]]}')
  if [ "$rieng" = 1 ]; then
    if [[ ! "$g_av" =~ ^[0-9]+$ ]] || [ "$g_av" -lt "$CAN_GOC_GB" ]; then vang "ổ hệ thống / còn ${g_av:-?} GB: cần ít nhất ${CAN_GOC_GB} GB trống (gói hệ thống, Docker, bản chép mã)"; loi=1
    else xanh "ổ hệ thống / trống ${g_av} GB"; fi
  fi
  return "$loi"
}

# G128 (G127 GĐ1): máy có ổ dữ liệu riêng gắn (bind) vào /home (sổ tay vận hành docs/OPERATIONS.md, mục 15): phiên systemd --user của
# user bot (user@<uid>.service, chạy lúc khởi động nhờ linger) chỉ được chạy khi /home ĐÃ gắn — ổ dữ liệu không lên thì bot không chạy
# trên /home rỗng của ổ hệ thống. Chỉ đặt cho uid của user bot (root và user khác không bị ảnh hưởng). /home không phải điểm gắn
# riêng: không làm gì. Gọi TRƯỚC linger (bật linger là user@ khởi động ngay).
SYSTEMD_DIR="${JEISTU_SYSTEMD_DIR:-/etc/systemd/system}"
DROPIN_TEN=g127-o-du-lieu.conf
drop_in_home() {   # drop_in_home <user>
  local u="$1" uid d f want
  if ! mountpoint -q /home 2>/dev/null; then xanh "/home nằm trên ổ hệ thống: không cần lớp chặn ổ dữ liệu cho $u"; return 0; fi
  uid="$(id -u "$u" 2>/dev/null)" || dung "không thấy tài khoản $u"
  d="$SYSTEMD_DIR/user@$uid.service.d"; f="$d/$DROPIN_TEN"
  want="$(printf '# G127: dịch vụ systemd --user của bot chỉ chạy khi /home (ổ dữ liệu) đã gắn\n[Unit]\nRequiresMountsFor=/home\n')"
  if [ -f "$f" ] && [ "$(cat "$f")" = "$want" ]; then xanh "lớp chặn ổ dữ liệu cho $u (user@$uid) đã có"; return 0; fi
  install -d -m 755 "$d"
  printf '%s\n' "$want" > "$f.moi" && chmod 644 "$f.moi" && mv -f "$f.moi" "$f" || dung "không ghi được $f"
  systemctl daemon-reload || dung "systemctl daemon-reload lỗi sau khi thêm $f"
  xanh "/home là ổ dữ liệu riêng: dịch vụ của $u (user@$uid) chỉ chạy khi /home đã gắn ($f)"
}

kiem_may() {
  buoc "Kiểm máy"
  local loi=0 id ver gb p
  . /etc/os-release 2>/dev/null || true
  id="${ID:-?}"; ver="${VERSION_ID:-?}"
  case "$id:$ver" in ubuntu:24.04|ubuntu:26.04) xanh "Ubuntu $ver" ;; *) vang "máy là ${PRETTY_NAME:-?}: bộ cài chỉ thử trên Ubuntu 24.04 / 26.04"; loi=1 ;; esac
  case "$(uname -m)" in x86_64) xanh "CPU x86_64" ;; *) vang "CPU $(uname -m): image chỉ dựng cho x86_64 (amd64)"; loi=1 ;; esac
  [ "$(ps -p 1 -o comm= 2>/dev/null)" = systemd ] && xanh "systemd đang chạy" || { vang "không có systemd (máy ảo / container đặc biệt?)"; loi=1; }
  gb="$(awk '/^MemTotal:/ {printf "%d", $2 / 1048576 + 0.5}' /proc/meminfo)"
  if [ "$gb" -lt 4 ]; then vang "RAM ${gb} GB: cần ít nhất 4 GB (8 GB nếu chạy từ 2 tài khoản trở lên)"; loi=1; else xanh "RAM ${gb} GB"; fi
  # Máy mới: 30 GB (router, model nhúng, image ~10 GB + dữ liệu). Thêm bản cài trên máy đã có bot: image dùng chung, 10 GB đủ.
  # BỔ SUNG 2 (thử ngắt giữa chừng): chạy lại sau khi đã qua chặng nền — phần đã cài chiếm sẵn đĩa, chỉ cần 10 GB cho phần còn lại.
  local can=30; { [ -n "$THEM" ] || da_xong nen; } && can=10
  # Chỉ máy thử (bản cai.sh chưa ghim, JEISTU_CAI_THU=1): đĩa chung của máy thử không đủ 30 GB trống.
  [ "${JEISTU_CAI_THU:-}" = 1 ] && [[ "${JEISTU_CAI_DIA_GB:-}" =~ ^[0-9]+$ ]] && can="$JEISTU_CAI_DIA_GB"
  kiem_dia "$can" || loi=1
  if command -v snap >/dev/null && snap list docker >/dev/null 2>&1; then vang "Docker đang cài bằng snap: gỡ trước (sudo snap remove docker) rồi chạy lại"; loi=1; fi
  p=20128
  if ss -ltnH "sport = :$p" 2>/dev/null | grep . >/dev/null && ! docker inspect jeistu-router >/dev/null 2>&1; then vang "cổng $p đang có chương trình khác nghe (router cần cổng này)"; loi=1; fi
  local h
  for h in ghcr.io api.github.com github.com download.docker.com; do
    if curl -fsS -o /dev/null --max-time 10 "https://$h/" 2>/dev/null || [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://$h/" 2>/dev/null)" != 000 ]; then xanh "ra được $h:443"
    else vang "không ra được $h:443 — mạng công ty phải cho phép HTTPS tới $h"; loi=1; fi
  done
  for h in line.me chat.zalo.me; do
    [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://$h/" 2>/dev/null)" != 000 ] && xanh "ra được $h:443" || vang "không ra được $h:443 (cần nếu dùng kênh $( [ $h = line.me ] && echo LINE || echo Zalo))"
  done
  local dev; dev="$(ip -4 route show default 2>/dev/null | awk '{print $5; exit}')"
  if [ -n "$dev" ] && ip -4 -o addr show dev "$dev" 2>/dev/null | grep ' dynamic ' >/dev/null; then vang "$dev lấy IP bằng DHCP: khởi động lại có thể đổi IP — nên đặt IP tĩnh"; fi
  case "$(timedatectl show -p Timezone --value 2>/dev/null)" in Etc/UTC|UTC) vang "múi giờ UTC: bộ cài sẽ đặt Asia/Ho_Chi_Minh" ;; esac
  [ "$loi" = 0 ] || { [ "$CHECK" = 1 ] && { vang "máy CHƯA đạt — sửa các dòng [!] ở trên"; exit 1; }; dung "máy chưa đạt yêu cầu (các dòng [!] ở trên)"; }
  xanh "máy đạt yêu cầu"
}

# ============================================================================================================
# Hỏi token (DUY NHẤT): ẩn chữ, đọc từ /dev/tty, cất root 0600. Tự động hoá: JEISTU_TOKEN_MA_FILE / JEISTU_TOKEN_ANH_FILE.
# ============================================================================================================
hoi_token() {
  local f="$1" cau="$2" src="$3" v=""
  [ -s "$f" ] && return 0
  if [ -n "$src" ]; then [ -r "$src" ] || dung "không đọc được $src"; install -m 600 "$src" "$f"; return 0; fi
  [ -r /dev/tty ] || dung "cần bàn phím để dán token (hoặc đặt JEISTU_TOKEN_MA_FILE / JEISTU_TOKEN_ANH_FILE)"
  read -r -s -p "$cau: " v < /dev/tty; echo
  v="$(printf '%s' "$v" | tr -d ' \r\n')"
  [ -n "$v" ] || dung "token trống"
  umask 077; printf '%s' "$v" > "$f"; chmod 600 "$f"; v=""
}

# ============================================================================================================
# Chặng 2: nền máy — gói, Docker (kho apt chính thức của Docker), user dịch vụ không sudo, múi giờ.
# ============================================================================================================
# BỔ SUNG 2 (thử ngắt giữa chừng): bị giết lúc dpkg đang cài thì gói nằm dở ("in a mess" / "unpacked but not configured") và apt từ
# chối chạy tiếp. Chữa trước mỗi chặng dùng apt: cấu hình nốt, cài lại gói hỏng (gói tải lại từ kho, không đoán).
# G131 A10: như install.sh — apt tự tải lại phần bị cắt; hỏng thì thử lại một lần --fix-missing; vẫn hỏng thì dừng, câu nói rõ.
APT_OPTS=(-o Acquire::Retries=5 -o Acquire::http::Timeout=60 -o Acquire::https::Timeout=60)
APT_DUNG="mạng cắt khi tải gói hệ thống (apt) — gõ lại đúng lệnh cài là làm tiếp"
apt_cai() {   # apt_cai <gói…> (im lặng, -qq)
  apt-get "${APT_OPTS[@]}" install -y -qq "$@" >/dev/null && return 0
  vang "tải gói bị ngắt — thử lại một lần (--fix-missing)"
  apt-get "${APT_OPTS[@]}" update -qq || true
  apt-get "${APT_OPTS[@]}" install -y -qq --fix-missing "$@" >/dev/null || dung "$APT_DUNG"
}
apt_capnhat() { apt-get "${APT_OPTS[@]}" update -qq || { vang "lấy danh sách gói bị ngắt — thử lại một lần"; apt-get "${APT_OPTS[@]}" update -qq || dung "$APT_DUNG"; }; }

chua_apt() {
  [ -n "$(dpkg --audit 2>/dev/null)" ] || return 0
  vang "lần trước bị ngắt giữa lúc cài gói — đang chữa (dpkg --configure -a, cài lại gói hỏng)"
  dpkg --configure -a >/dev/null 2>&1 || true
  local hong; hong="$(dpkg --audit 2>/dev/null | sed -n 's/^ \([a-z0-9][a-z0-9.+:-]*\) .*/\1/p' | sort -u | tr '\n' ' ')"
  # shellcheck disable=SC2086
  [ -z "$hong" ] || apt-get "${APT_OPTS[@]}" install -y -qq --reinstall $hong >/dev/null 2>&1 || true
  apt-get "${APT_OPTS[@]}" install -f -y -qq >/dev/null 2>&1 || true
  [ -z "$(dpkg --audit 2>/dev/null)" ] || dung "gói hệ thống vẫn hỏng sau khi chữa: sudo dpkg --configure -a && sudo apt-get install -f, rồi chạy lại lệnh cài"
  xanh "đã chữa gói cài dở"
}

nen_may() {
  buoc "Nền máy: gói hệ thống, Docker, tài khoản dịch vụ"
  chua_apt
  apt_capnhat
  apt_cai git curl ca-certificates gnupg jq openssl ufw acl sqlite3 unzip
  if ! command -v docker >/dev/null || ! docker compose version >/dev/null 2>&1; then
    install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc
    . /etc/os-release
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${UBUNTU_CODENAME:-$VERSION_CODENAME} stable" \
      > /etc/apt/sources.list.d/docker.list
    apt_capnhat
    apt_cai docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    systemctl enable --now docker >/dev/null
  fi
  docker info >/dev/null 2>&1 || dung "Docker cài xong nhưng chưa chạy (systemctl status docker)"
  xanh "Docker $(docker version --format '{{.Server.Version}}')"
  if ! id "$SVC_USER" >/dev/null 2>&1; then
    useradd --create-home --shell /usr/sbin/nologin --comment "Jeistu bot" "$SVC_USER"
    xanh "tạo tài khoản dịch vụ $SVC_USER (không sudo, không đăng nhập được)"
  fi
  getent group jeistu-tro-ly >/dev/null || groupadd --system jeistu-tro-ly
  nhom_bot "$SVC_USER"
  drop_in_home "$SVC_USER"
  loginctl enable-linger "$SVC_USER"
  case "$(timedatectl show -p Timezone --value 2>/dev/null)" in Etc/UTC|UTC) timedatectl set-timezone Asia/Ho_Chi_Minh 2>/dev/null && xanh "múi giờ Asia/Ho_Chi_Minh" ;; esac
}

# G144 B8: trí nhớ dài hạn (OpenViking + model nhúng, khoảng 1,5 GB RAM) do CHỦ chọn, kèm khuyến nghị theo RAM đo được (dưới 6 GB:
# khuyên tắt — cùng ngưỡng với cảnh báo của install.sh). Trước G144: cảnh báo "nên ENABLE_OPENVIKING=0" nhưng vẫn cài 1 (gmktec 4 GB).
# Thứ tự: --tri-nho co|khong → hỏi ở terminal (Enter = theo khuyến nghị) → không có terminal (chạy với </dev/null): theo khuyến nghị và
# NÓI RÕ đã chọn gì + đổi ở đâu. In câu ra stderr (stdout của hàm là giá trị 1 / 0). Bản cài đang có (chạy lại): giữ lựa chọn đã ghi.
ram_gb() { awk '/^MemTotal:/ {printf "%d", $2 / 1048576 + 0.5}' "${JEISTU_MEMINFO:-/proc/meminfo}" 2>/dev/null || echo 0; }
chon_tri_nho() {
  local gb khuyen tl="" conf_cu="$ETC/install-${THEM:-chinh}.conf"
  if [ -z "$TRI_NHO" ] && [ -r "$conf_cu" ] && grep -q '^ENABLE_OPENVIKING=[01]$' "$conf_cu"; then
    sed -n 's/^ENABLE_OPENVIKING=\([01]\)$/\1/p' "$conf_cu" | tail -n 1; return 0
  fi
  gb="$(ram_gb)"
  if [ "${gb:-0}" -gt 0 ] && [ "$gb" -lt 6 ]; then khuyen=khong; else khuyen=co; fi
  case "$TRI_NHO" in
    co|khong) tl="$TRI_NHO" ;;
    *) if [ "${JEISTU_KHONG_HOI:-0}" != 1 ] && [ -r /dev/tty ] && [ -w /dev/tty ] && { : < /dev/tty; } 2>/dev/null; then
         local hoi
         read -r -p "Bật trí nhớ dài hạn (bot tự rút điều đáng nhớ; tốn khoảng 1,5 GB RAM)? Máy có ${gb} GB, khuyên: $([ "$khuyen" = co ] && echo BẬT || echo TẮT). [c = bật / k = tắt, Enter = theo khuyên]: " hoi < /dev/tty 2>/dev/tty || hoi=""
         case "$hoi" in c|C|co|có) tl=co ;; k|K|khong|không) tl=khong ;; *) tl="$khuyen" ;; esac
       else
         tl="$khuyen"
         echo "  [i] Không có terminal để hỏi: trí nhớ dài hạn $([ "$tl" = co ] && echo BẬT || echo TẮT) theo khuyến nghị (máy ${gb} GB RAM). Đổi: chạy lại với --tri-nho co|khong, hoặc dashboard › Trí nhớ." >&2
       fi ;;
  esac
  if [ "$tl" = co ] && [ "$khuyen" = khong ]; then
    echo "  [!] Trí nhớ dài hạn BẬT theo lựa chọn của chủ dù máy chỉ ${gb} GB RAM: nên chạy một tài khoản." >&2
  fi
  [ "$tl" = co ] && echo 1 || echo 0
}

# nhom_bot <user>: nhóm docker (dashboard còn dùng Docker trực tiếp: trí nhớ, sao lưu) + jeistu-tro-ly (socket trợ lý máy). Phiên systemd
# của user (user@<uid>) chỉ mang các nhóm có LÚC NÓ KHỞI ĐỘNG: thêm nhóm khi tài khoản đã có và user@ đang chạy (linger bật sẵn từ bot
# cũ / có phiên đăng nhập) thì dashboard không mở được socket ("Chưa nối được trợ lý máy") tới khi user@ khởi động lại (G144 B1, gmktec
# 21/11). Vì vậy: vừa thêm nhóm mà user@ đang chạy → khởi động lại user@ (dịch vụ của user bot chạy lại vài giây; Docker không đụng).
nhom_bot() {
  local u="$1" moi="" g uid
  for g in docker jeistu-tro-ly; do
    id -nG "$u" | tr ' ' '\n' | grep -x "$g" >/dev/null && continue
    usermod -aG "$g" "$u"
    moi="${moi:+$moi, }$g"
  done
  [ -n "$moi" ] || return 0
  uid="$(id -u "$u")"
  if systemctl is-active --quiet "user@$uid.service"; then
    systemctl restart "user@$uid.service" || vang "chưa khởi động lại được phiên dịch vụ của $u: chạy  sudo systemctl restart user@$uid.service"
    xanh "thêm $u vào nhóm $moi; khởi động lại phiên dịch vụ của $u để nhận nhóm mới (dashboard nối được trợ lý máy)"
  else
    xanh "thêm $u vào nhóm $moi"
  fi
}

# ============================================================================================================
# Chặng 3: khoá ký + kho image + danh sách phát hành (kiểm chữ ký).
# ============================================================================================================
ky_va_danh_sach() {
  buoc "Kiểm chữ ký bản phát hành"
  # Gốc tin cậy: mã băm của lib/ky.sh (root nạp) và cosign.pub GHIM TRONG chính tệp này (scripts/mac/dung-cai-dat.sh điền khi dựng
  # repo cai-dat; người cài so mã băm cai.sh với sổ tay nội bộ) — kẻ chiếm repo công khai không thay riêng hai tệp kia được.
  ghim "$HERE/lib/ky.sh" "$GHIM_KY_SH" "lib/ky.sh"
  if [ ! -s "$ETC/cosign.pub" ]; then
    ghim "$HERE/cosign.pub" "$GHIM_COSIGN_PUB" "cosign.pub"
    install -m 644 "$HERE/cosign.pub" "$ETC/cosign.pub" 2>/dev/null || dung "thiếu khoá công khai cosign.pub cạnh cai.sh"
  fi
  [ -s "$ETC/kho-image" ] || printf '%s\n' "${JEISTU_KHO_IMAGE:-$KHO_MAC_DINH}" > "$ETC/kho-image"
  # shellcheck source=lib/ky.sh
  . "$HERE/lib/ky.sh"
  ky_dang_nhap "$ETC/ghcr-token" || dung "token đọc image không dùng được"
  install -d -m 750 "$STATE/danh-sach"
  local ref cid d="$STATE/danh-sach"
  ref="$(ky_kho)/jeistu-phat-hanh:${PB:-moi-nhat}"
  DOCKER_CONFIG="$KY_DOCKER_CONFIG" docker pull -q "$ref" >/dev/null 2>&1 || dung "không tải được danh sách phát hành ${PB:-mới nhất} ($ref)"
  cid="$(docker create "$ref" /khong-chay)"
  docker cp "$cid:/release.json" "$d/release.json" >/dev/null; docker cp "$cid:/release.json.sigstore.json" "$d/release.json.sigstore.json" >/dev/null
  docker rm -f "$cid" >/dev/null
  ky_kiem_tep "$d/release.json" "$d/release.json.sigstore.json" || dung "danh sách phát hành SAI CHỮ KÝ — dừng"
  REL="$d/release.json"
  # Chạy lại trên máy đã cài: KHÔNG lùi về danh sách cũ hơn bản đang chạy (chống hạ cấp như cap-nhat.sh; về bản trước = Quay lại).
  if [ -s "$STATE/dang-chay.json" ]; then
    local cu moi; cu="$(jq -r .version "$STATE/dang-chay.json" 2>/dev/null)" moi="$(jq -r .version "$REL")"
    [[ "$cu" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || dung "không đọc được bản đang chạy ($STATE/dang-chay.json) — dừng để không mất chống hạ cấp"
    [ "$(printf '%s\n%s\n' "$cu" "$moi" | sort -V | head -n 1)" = "$cu" ] || dung "bản $moi CŨ HƠN bản đang chạy $cu — không cài lùi (về bản trước: Bảo trì › Quay về bản trước)"
  fi
  if [ -n "$KHOI_PHUC" ]; then
    local bk="$KP_BK" moi2; moi2="$(jq -r .version "$REL")"
    [[ "$bk" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "$(printf '%s\n%s\n' "$bk" "$moi2" | sort -V | tail -n 1)" != "$moi2" ] \
      && dung "bản sao lưu từ bot $bk MỚI HƠN bản cài $moi2 — dữ liệu không chuyển xuống được (bỏ --phien-ban hoặc chọn ≥ $bk)"
  fi
  xanh "bản phát hành $(jq -r .version "$REL") (router $(jq -r .router.version "$REL")) — chữ ký đúng"
}

# ============================================================================================================
# BỔ SUNG 2 — khôi phục: mở + kiểm bản sao lưu (máy chưa có node: chỉ age + jq + tar), chọn bản bot ghi trong bản.
# ============================================================================================================
mo_ban_sao_luu() {
  buoc "Mở bản sao lưu"
  command -v age >/dev/null || apt_cai age
  # Giải + mở ngay (cần biết bản bot TRƯỚC khi chọn danh sách phát hành); kiểm mã băm từng phần + router ở khoi-phuc.sh mo sau khi
  # có bản chép root của mã (cai-dat chỉ mang cai.sh + lib/ky.sh + cosign.pub).
  if [ ! -s "$KP_DIR/OFFSITE.json" ]; then
    rm -rf "$KP_DIR"; install -d -m 700 "$KP_DIR"
    age -d -i "$KP_KHOA" -o "$KP_DIR/.goi.tar" "$KHOI_PHUC" || { rm -rf "$KP_DIR"; dung "không giải được bản sao lưu: sai tệp khoá hoặc tệp hỏng"; }
    # Chỉ tệp thường + thư mục (không symlink / liên kết) — như khoi-phuc.sh giai_an_toan.
    [[ "$(tar -tvf "$KP_DIR/.goi.tar" | cut -c1 | sort -u | tr -d '\n')" =~ ^[-d]*$ ]] || { rm -rf "$KP_DIR"; dung "bản sao lưu có symlink / liên kết — từ chối"; }
    tar -xf "$KP_DIR/.goi.tar" -C "$KP_DIR" --no-same-owner --no-same-permissions || { rm -rf "$KP_DIR"; dung "bản sao lưu hỏng"; }
    rm -f "$KP_DIR/.goi.tar"
    [ -s "$KP_DIR/OFFSITE.json" ] || { rm -rf "$KP_DIR"; dung "tệp không phải bản sao lưu ngoài máy (thiếu OFFSITE.json)"; }
  fi
  local b; b="$(jq -r '[.parts[].path | select(test("^bot/[A-Za-z0-9._-]+$"))][0] // ""' "$KP_DIR/OFFSITE.json")"
  [ -n "$b" ] && [ -f "$KP_DIR/$b" ] || dung "bản sao lưu không có phần bot"
  KP_BK="$( { tar -xzOf "$KP_DIR/$b" ./MANIFEST.json 2>/dev/null || tar -xzOf "$KP_DIR/$b" MANIFEST.json; } | jq -r '.bot // ""')"
  xanh "bản sao lưu tạo $(jq -r '.createdAt // "?"' "$KP_DIR/OFFSITE.json") (bot ${KP_BK:-?})"
  # Bản bot: đúng bản ghi trong bản sao lưu nếu có danh sách ký cho bản đó (≥ 3.8.0); cũ hơn → bản mới nhất (dữ liệu chuyển lên).
  # --them: máy đã chạy một bản (router, bản chép root dùng chung) — không chọn bản theo bản sao lưu (chống hạ cấp vẫn kiểm bên dưới).
  if [ -z "$THEM" ] && [ -z "$PB" ] && [[ "$KP_BK" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "$(printf '%s\n3.8.0\n' "$KP_BK" | sort -V | head -n 1)" = 3.8.0 ]; then
    PB="$KP_BK"; xanh "cài đúng bản bot của bản sao lưu: $PB (muốn bản mới hơn: --phien-ban X.Y.Z)"
  fi
}
kiem_ban_sao_luu() {   # sau khi có bản chép root: mã băm từng phần (OFFSITE.json) + giải phần router
  [ -s "$KP_DIR/tom-tat.json" ] && return 0
  local a=(mo --da-giai --ra "$KP_DIR")
  [ -z "$KP_ROUTER" ] || a+=(--router "$KP_ROUTER"); [ -z "$KP_KHOA_ROUTER" ] || a+=(--khoa-router "$KP_KHOA_ROUTER")
  bash "$LIBDIR/khoi-phuc.sh" "${a[@]}" || dung "bản sao lưu không qua được bước kiểm (xem /var/log/jeistu-khoi-phuc.log)"
  xanh "mã băm từng phần khớp OFFSITE.json"
  if [ -n "$THEM" ]; then xanh "bản cài thêm: router chung GIỮ NGUYÊN, bản này nhận khoá router mới"; return 0; fi
  [ "$(jq -r .router "$KP_DIR/tom-tat.json")" = true ] && xanh "có dữ liệu router (khôi phục TRƯỚC khi khởi tạo)" \
    || vang "bản KHÔNG có router (hoặc thiếu --khoa-router): router cài mới tinh, thêm lại nhà cung cấp trên trang router"
}

# ============================================================================================================
# Chặng 4: mã — bản root (cho trợ lý máy / bộ cập nhật) + bản của user dịch vụ (bot chạy), đúng commit trong danh sách.
# ============================================================================================================
clone_dung() {   # clone_dung <repo> <tag> <commit> <đích> <tệp token> [user]
  local repo="$1" tag="$2" commit="$3" dest="$4" tok="$5" u="${6:-}" ask head
  ask="$(mktemp)"; printf '#!/bin/sh\ncase "$1" in Username*) echo x-access-token ;; *) cat %q ;; esac\n' "$tok" > "$ask"; chmod 755 "$ask"
  if [ -n "$u" ]; then chmod 644 "$ask"; chmod 755 "$ask"; fi
  # Đã có thư mục mà khác commit của danh sách (danh sách mới hơn giữa hai lần chạy): bản root thì lấy lại; bản của user chỉ lấy
  # lại khi bot CHƯA cài xong (dời bản cũ sang .cu-<giờ>, không xoá) — máy đang chạy thì cập nhật bằng cap-nhat.sh.
  if [ -d "$dest/.git" ]; then
    if [ -n "$u" ]; then head="$(sudo -H -u "$u" git -C "$dest" rev-parse HEAD 2>/dev/null || true)"; else head="$(git -C "$dest" rev-parse HEAD 2>/dev/null || true)"; fi
    if [ "$head" != "$commit" ]; then
      if [ -z "$u" ]; then rm -rf "$dest"
      elif ! da_xong bot; then mv "$dest" "$dest.cu-$(date +%Y%m%d%H%M%S)"
      fi
    fi
  fi
  if [ ! -d "$dest/.git" ]; then
    if [ -n "$u" ]; then sudo -H -u "$u" env GIT_ASKPASS="$ask" GIT_TERMINAL_PROMPT=0 git -c advice.detachedHead=false clone -q --branch "$tag" "$repo" "$dest"
    else env GIT_ASKPASS="$ask" GIT_TERMINAL_PROMPT=0 git -c advice.detachedHead=false clone -q --branch "$tag" "$repo" "$dest"; fi || { rm -f "$ask"; return 1; }
  fi
  rm -f "$ask"
  if [ -n "$u" ]; then head="$(sudo -H -u "$u" git -C "$dest" rev-parse HEAD)"; else head="$(git -C "$dest" rev-parse HEAD)"; fi
  [ "$head" = "$commit" ] || { vang "$dest ở $head, danh sách ghi $commit"; return 1; }
}

lay_ma() {
  buoc "Lấy mã bot đúng bản phát hành"
  local tag commit v uh
  tag="$(jq -r .bot.tag "$REL")"; commit="$(jq -r .bot.commit "$REL")"; v="$(jq -r .version "$REL")"
  ROOT_MA="$LIBDIR/ma-$v"
  install -d -m 755 "$LIBDIR"
  printf '%s\n' "$REPO_BOT" > "$ETC/repo-bot"; chmod 644 "$ETC/repo-bot"
  clone_dung "$REPO_BOT" "$tag" "$commit" "$ROOT_MA" "$ETC/github-token" || dung "không lấy được mã bot $tag (token đọc mã sai / hết hạn / thiếu quyền repo)"
  chown -R root:root "$ROOT_MA"; chmod -R go-w "$ROOT_MA"
  uh="$(getent passwd "$SVC_USER" | cut -d: -f6)"
  BOT_DIR="$uh/jeistu-bot${THEM:+-$THEM}"
  # Token đọc mã cho nút Cập nhật bot (git-auth.js đọc qua GIT_ASKPASS từ tệp 600; không vào dòng lệnh / .git/config).
  install -d -m 700 -o "$SVC_USER" -g "$SVC_USER" "$uh/.config" "$uh/.config/jeistu"
  install -m 600 -o "$SVC_USER" -g "$SVC_USER" "$ETC/github-token" "$uh/.config/jeistu/github-token"
  clone_dung "$REPO_BOT" "$tag" "$commit" "$BOT_DIR" "$uh/.config/jeistu/github-token" "$SVC_USER" || dung "không lấy được mã bot cho $SVC_USER"
  ADDON_DIR="" ROOT_ADDON=""
  if [ "$(jq -r '.addon != null' "$REL")" = true ] && [ "$REPO_ADDON" != khong ]; then
    ADDON_DIR="$uh/jeistu-bot-pro${THEM:+-$THEM}"
    if clone_dung "$REPO_ADDON" "$(jq -r .addon.tag "$REL")" "$(jq -r .addon.commit "$REL")" "$ADDON_DIR" "$uh/.config/jeistu/github-token" "$SVC_USER"; then
      # Bản root của add-on: phần chạy bằng root (addon-system.sh, studio-system.sh) lấy từ đây, KHÔNG từ thư mục của user bot.
      ROOT_ADDON="$LIBDIR/addon-$v"
      clone_dung "$REPO_ADDON" "$(jq -r .addon.tag "$REL")" "$(jq -r .addon.commit "$REL")" "$ROOT_ADDON" "$ETC/github-token" \
        && chown -R root:root "$ROOT_ADDON" && chmod -R go-w "$ROOT_ADDON" || ROOT_ADDON=""
      xanh "add-on $(jq -r .addon.tag "$REL")"
    else vang "không lấy được add-on (token không có quyền repo add-on?) — cài lõi trước, thêm add-on sau"; ADDON_DIR=""; fi
  fi
  xanh "mã bot $tag ($commit) — khớp danh sách"
  kiem_hermes_ghim "$REL" "$ROOT_MA"
}

# G124 BỔ SUNG 5: commit Hermes trong danh sách đã ký phải trùng commit mã bot ghim (deploy/ubuntu/lib/hermes-ghim.sh của ĐÚNG bản
# vừa lấy). install.sh còn kiểm lại commit thật của bản Hermes tải về. Danh sách cũ (≤ 3.8.x) không có trường này: chỉ install.sh kiểm.
kiem_hermes_ghim() {   # kiem_hermes_ghim <danh sách> <thư mục mã bot>
  local ds ma
  ds="$(jq -r '.hermes.commit // ""' "$1")"
  [ -n "$ds" ] || { vang "danh sách không ghi commit Hermes (bản cũ) — bộ cài bot tự kiểm commit Hermes"; return 0; }
  ma="$(bash -c '. "$1" && printf %s "$HERMES_COMMIT"' _ "$2/deploy/ubuntu/lib/hermes-ghim.sh" 2>/dev/null)"
  [ "$ds" = "$ma" ] || dung "Hermes trong danh sách phát hành (${ds:0:12}) khác bản mã bot ghim (${ma:-không đọc được}) — dừng, không cài"
  xanh "Hermes $(jq -r .hermes.tag "$1") @ ${ds:0:12} — khớp danh sách"
}

# ============================================================================================================
# Chặng 6: router từ image có ký; khoá router cho bot giao thẳng vào tệp của user dịch vụ.
# ============================================================================================================
router() {
  buoc "JeistuRouter (image dựng sẵn, có ký)"
  printf 'THU_MUC=/opt/jeistu/router\n' > "$ETC/router.env"
  if [ -n "$THEM" ]; then
    # Tên khoá RIÊNG cho từng bản cài thêm (BỔ SUNG 2, thử máy: bản Web thứ hai cùng kênh → "hermes-web" đã có → cap-khoa hỏng).
    # Chạy lại: khoá đã cấp mà tệp giao đã được install.sh nạp + xoá thì bỏ qua (khoá đã nằm trong config.yaml của bản cài).
    local k uh; uh="$(getent passwd "$SVC_USER" | cut -d: -f6)"
    for k in "hermes-$KENH-$THEM" "openviking-$KENH-$THEM"; do
      [ -s "$uh/.config/jeistu/khoa-router/$k" ] || da_xong "khoa-$k" && continue
      bash "$LIBDIR/router-cai.sh" cap-khoa --ten "$k" --nguoi-dung "$SVC_USER" || { [ "${k%%-*}" = openviking ] && continue; dung "router không cấp được khoá $k cho bản cài thêm"; }
      danh_dau "khoa-$k"
    done
  else
    local kp=(); [ -n "$KHOI_PHUC" ] && [ -d "$KP_DIR/router-giai" ] && kp=(--khoi-phuc-tu "$KP_DIR/router-giai")
    bash "$LIBDIR/router-cai.sh" cai --anh "$(jq -r .router.image "$REL")" --nguoi-dung "$SVC_USER" --khoa "hermes-$KENH,openviking-$KENH" ${kp[@]+"${kp[@]}"} \
      || dung "cài router không được"
  fi
}

# ============================================================================================================
# Chặng 7: bot — install.sh của bản ROOT, cài vào thư mục mã của user dịch vụ, câu trả lời sinh tự động (không nano).
# ============================================================================================================
# G133: lựa chọn mở dashboard trong mạng nội bộ của bản cài này: sổ bản cài đã có → giữ (thiếu dòng = máy cũ = 1); bản cài mới → 0.
lan_ban_cai() {
  local f="$ETC/ban-cai.d/${THEM:-chinh}.env" v
  if [ -f "$f" ]; then v="$(sed -n 's/^DASHBOARD_LAN=\([01]\)$/\1/p' "$f" | tail -n 1)"; printf '%s' "${v:-1}"; else printf '0'; fi
}
cai_bot() {
  buoc "Bot Jeistu kênh $KENH"
  local conf ip uh
  # G133: lựa chọn mở LAN đọc MỘT lần, TRƯỚC mọi khối ghi tệp (chuyển hướng "> tệp" cắt rỗng tệp trước khi chạy khối — rà /code-review).
  local lan; lan="$(lan_ban_cai)"
  uh="$(getent passwd "$SVC_USER" | cut -d: -f6)"
  ip="$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n 1)"
  conf="$ETC/install-${THEM:-chinh}.conf"
  local ov; ov="$(chon_tri_nho)"   # G144 B8: TRƯỚC khi ghi đè tệp câu trả lời (chạy lại giữ lựa chọn đã ghi trong đó)
  umask 077
  {
    echo "INSTALL_USER=$SVC_USER"
    echo "BOT_DIR=$BOT_DIR"
    echo "DASHBOARD_IP=${ip:-127.0.0.1}"
    # G133 mục 3: bản cài MỚI chỉ mở dashboard qua Tailscale + trên máy (DASHBOARD_LAN=0); bản cài đang có (chạy lại "sửa lỗi cài") giữ
    # lựa chọn đã ghi trong sổ bản cài, máy cũ chưa ghi = mở mạng nội bộ như trước (install.sh chỉ ghi .env khi chưa có).
    echo "DASHBOARD_LAN=$lan"
    echo "ENABLE_UFW=0"
    echo "ENABLE_OPENVIKING=$ov"
    echo "UPDATE_TOKEN_FILE=$uh/.config/jeistu/github-token"
    # Add-on qua HTTPS + token đọc mã (scripts/addon-lib.js: dạng owner/tên bị coi là SSH và đòi deploy key).
    [ -z "${ADDON_DIR:-}" ] || { echo "ADDON_REPO=$REPO_ADDON"; echo "ADDON_TOKEN_FILE=$uh/.config/jeistu/github-token"; }
    echo "ROUTER_URL=http://127.0.0.1:20128/v1"
    # Bản cài thêm: tệp khoá router tên riêng (install.sh mặc định tìm hermes-<kênh> / openviking-<kênh>).
    if [ -n "$THEM" ]; then
      [ ! -s "$uh/.config/jeistu/khoa-router/hermes-$KENH-$THEM" ] || echo "ROUTER_KEY_FILE=$uh/.config/jeistu/khoa-router/hermes-$KENH-$THEM"
      [ ! -s "$uh/.config/jeistu/khoa-router/openviking-$KENH-$THEM" ] || echo "OV_VLM_API_KEY_FILE=$uh/.config/jeistu/khoa-router/openviking-$KENH-$THEM"
    fi
    echo "TZ=Asia/Ho_Chi_Minh"
    # G131 A7: bộ cài bot chạy dưới cai.sh — không in link thiết lập / bước tiếp theo riêng (cai.sh in MỘT link cuối lượt).
    echo "DUOI_CAI=1"
  } > "$conf"
  # umask 077 chỉ cho tệp câu trả lời; bộ cài chạy với umask thường (khoá apt, thư mục hệ thống phải đọc được).
  umask 022
  chua_apt
  bash "$ROOT_MA/deploy/ubuntu/install.sh" --yes --kenh "$KENH" --config "$conf" --skip ufw || dung "bộ cài bot báo lỗi (xem $LOGF)"
  # Phần cần root của add-on trong cùng lượt sudo (bubblewrap / AppArmor / Chromium / LibreOffice).
  if [ -n "${ROOT_ADDON:-}" ]; then
    # Bản root của add-on là nguồn gộp (không có kenh.env cạnh script): --kenh. addon-system.sh chạy bằng root chỉ làm phần hệ thống
    # (bubblewrap, AppArmor) rồi dừng; phần còn lại (Chromium vào HOME, ghi .env của Hermes) chạy DƯỚI user bot từ bản của user.
    [ ! -f "$ROOT_ADDON/deploy/ubuntu/addon-system.sh" ] || JEISTU_NGUOI_BOT="$SVC_USER" bash "$ROOT_ADDON/deploy/ubuntu/addon-system.sh" --kenh "$KENH" || vang "addon-system.sh (phần hệ thống) báo lỗi"
    # G131 A7: tài khoản bot để studio-system.sh kiểm systemd --user đúng người (root không có phiên user).
    [ ! -f "$ROOT_ADDON/deploy/ubuntu/studio-system.sh" ] || JEISTU_NGUOI_BOT="$SVC_USER" bash "$ROOT_ADDON/deploy/ubuntu/studio-system.sh" || vang "studio-system.sh báo lỗi"
    if [ -f "$ADDON_DIR/deploy/ubuntu/addon-system.sh" ]; then
      sudo -H -u "$SVC_USER" env XDG_RUNTIME_DIR="/run/user/$(id -u "$SVC_USER")" PATH="$uh/.local/bin:/usr/local/bin:/usr/bin:/bin" \
        bash -c 'cd "$1" && bash deploy/ubuntu/addon-system.sh --kenh "$2"' _ "$ADDON_DIR" "$KENH" </dev/null \
        || vang "addon-system.sh (phần của user bot) báo lỗi"
      # G144 B2: </dev/null — phần của user bot không bao giờ hỏi gì ở terminal (gmktec 21/11: sudo-rs "sudo -v" trên pty riêng bị dừng
      # SIGTTIN, câu hỏi mật khẩu vào /dev/null → lệnh cài treo vô hạn). Phần hệ thống đã làm bằng root ở trên.
    fi
  fi
  # Sổ bản cài cho trợ lý máy / bộ cập nhật.
  local ten="${THEM:-chinh}" pre home_k
  pre="$(sed -n "s/^KENH_ENV_PREFIX=['\"]\{0,1\}\([A-Z_]*\)['\"]\{0,1\}$/\1/p" "$ROOT_MA/kenh/$KENH/kenh.env" | head -1)"
  home_k="$(sed -n "s/^KENH_HOME_DIR=['\"]\{0,1\}\([^'\"]*\)['\"]\{0,1\}$/\1/p" "$ROOT_MA/kenh/$KENH/kenh.env" | head -1)"
  install -d -m 755 "$ETC/ban-cai.d"
  {
    echo "USER=$SVC_USER"; echo "BOT_DIR=$BOT_DIR"; echo "KENH=$KENH"; echo "ENV_PREFIX=$pre"; echo "DASHBOARD_LAN=$lan"
    echo "SVC_ENV=$uh/$home_k/services/compose.env"; echo "COMPOSE_FILE=$BOT_DIR/kenh/$KENH/docker-compose.yml"
    # G131 A6: bản nguồn add-on của bộ cài (chạy addon-system.sh phần user) — bộ cập nhật đưa nó lên đúng bản của danh sách.
    [ -z "${ADDON_DIR:-}" ] || echo "ADDON_DIR=$ADDON_DIR"
    # Cổng ra ngoài của bản cài (đọc MỘT lần ngay sau khi bộ cài của root vừa ghi .env), chỉ nhận số.
    sed -n "s/^${pre}\(DASHBOARD_PORT\|ROUTER_FORWARD_PORT\)=\([0-9]\{4,5\}\)\$/\1=\2/p" "$BOT_DIR/.env" | sort -u
    # Cổng chuyển tiếp router: .env không ghi thì là mặc định của kênh (kenh.env của bản root).
    grep -q "^${pre}ROUTER_FORWARD_PORT=" "$BOT_DIR/.env" \
      || sed -n "s/^KENH_PORT_ROUTER_FORWARD=['\"]\{0,1\}\([0-9]\{4,5\}\)['\"]\{0,1\}$/ROUTER_FORWARD_PORT=\1/p" "$ROOT_MA/kenh/$KENH/kenh.env"
  } > "$ETC/ban-cai.d/$ten.env"
  chmod 644 "$ETC/ban-cai.d/$ten.env"
}

# ============================================================================================================
# Chặng 8: tường lửa — tự nhận cổng SSH (sshd -T + phiên đang nối), giữ luật sẵn có, chỉ thêm luật thiếu rồi mới bật; hẹn giờ 10 phút
# hoàn lại các cổng của bot vừa mở (KHÔNG tắt ufw), trang thiết lập mở được → hẹn giờ huỷ (G144 B4–B6).
# ============================================================================================================
co_tailscale() { ip link show tailscale0 >/dev/null 2>&1 || command -v tailscale >/dev/null 2>&1; }
# lan_cong <sổ bản cài> <cổng>: lựa chọn chủ đổi ở Bảo trì (dashboard-lan.conf) thắng; không có → sổ bản cài; máy cũ → 1.
lan_cong() {
  local v=""
  [ -r "$ETC/dashboard-lan.conf" ] && v="$(sed -n "s/^$2=\([01]\)\$/\1/p" "$ETC/dashboard-lan.conf" | tail -n 1)"
  [ -n "$v" ] || v="$(sed -n 's/^DASHBOARD_LAN=\([01]\)$/\1/p' "$1" | tail -n 1)"
  printf '%s' "${v:-1}"
}
# G144 B4: luật ufw SSH sẵn có cho cổng $1 (đọc `ufw show added`, đọc được cả khi ufw đang tắt): "all" (mọi mạng, kể cả `limit` và hồ sơ
# OpenSSH), hoặc danh sách chỗ được phép: "ts" (tailscale0), địa chỉ / dải IP của "from", "card" (card mạng khác); rỗng = không có luật.
luat_ssh() {
  local p="$1" dong kq="" tok
  while IFS= read -r dong; do
    case "$dong" in "ufw allow "*|"ufw limit "*) ;; *) continue ;; esac
    dong="$(printf '%s' "$dong" | sed -E "s/ comment '[^']*'\$//; s/ comment \"[^\"]*\"\$//")"
    if ! grep -Eq "(^| )(${p}(/tcp)?|port ${p})( |$)" <<< "$dong"; then
      { [ "$p" = 22 ] && grep -Eq " (OpenSSH|ssh)( |$)" <<< "$dong"; } || continue   # hồ sơ ứng dụng của sshd
    fi
    if grep -q ' in on tailscale0' <<< "$dong"; then tok=ts
    elif grep -Eq ' from [^ ]+' <<< "$dong"; then
      tok="$(printf '%s\n' "$dong" | sed -E 's/.* from ([^ ]+).*/\1/')"
      [ "$tok" = any ] && tok=all
    elif grep -q ' in on ' <<< "$dong"; then tok=card
    else tok=all; fi
    kq="$kq $tok"
  done < <(ufw show added 2>/dev/null)
  case " $kq " in *" all "*) printf all ;; *) printf '%s' "${kq# }" ;; esac
}
ip4so() { local IFS=.; set -- $1; [ $# = 4 ] || return 1; local x; for x in "$@"; do [[ "$x" =~ ^[0-9]{1,3}$ ]] && [ "$x" -le 255 ] || return 1; done
  echo $(( ($1 << 24) + ($2 << 16) + ($3 << 8) + $4 )); }
# Chỗ được phép $2 (một mục của luat_ssh) có phủ địa chỉ người nối $1 không.
phu_ssh() {
  local peer="$1" t="$2" n b m
  case "$t" in
    ts) grep -Eq '^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.' <<< "$peer" ;;
    card) return 1 ;;   # luật theo card mạng khác: không biết phiên có qua card đó → coi như KHÔNG phủ (mở thêm, không mất đường vào)
    */*) n="$(ip4so "$peer")" && b="$(ip4so "${t%/*}")" && m="${t#*/}" && [[ "$m" =~ ^[0-9]+$ ]] && [ "$m" -le 32 ] || return 1
         [ "$m" = 0 ] || [ $(( (n ^ b) >> (32 - m) )) = 0 ] ;;
    *) [ "$peer" = "$t" ] ;;
  esac
}
# G144 B4: có phiên SSH đang nối tới cổng $1 mà KHÔNG chỗ được phép nào trong $2 (luat_ssh) phủ không. Không có phiên: không (giữ luật).
ssh_khong_phu() {
  local p="$1" cho="$2" peer t ok
  while read -r peer; do
    peer="${peer%:*}"; peer="${peer#[}"; peer="${peer%]}"; peer="${peer#::ffff:}"
    ok=1
    for t in $cho; do phu_ssh "$peer" "$t" && { ok=0; break; }; done
    [ "$ok" = 0 ] || return 0
  done < <(ss -tnH state established "( sport = :$p )" 2>/dev/null | awk '{print $NF}')
  return 1
}
# Luật y hệt (bỏ ghi chú) đã có trong `ufw show added`? (ufw bỏ qua luật trùng mà vẫn trả mã 0.)
co_luat() {
  local x="ufw $*" d
  while IFS= read -r d; do
    d="$(printf '%s' "$d" | sed -E "s/ comment '[^']*'\$//; s/ comment \"[^\"]*\"\$//")"
    [ "$d" = "$x" ] && return 0
  done < <(ufw show added 2>/dev/null)
  return 1
}
# them_luat <ghi chú: ssh | bot> <tham số ufw…>: thêm luật VÀ ghi vào danh sách của lượt cài này (hẹn giờ chỉ hoàn lại luật trong đó).
# G144 (rà độc lập): luật ĐÃ CÓ từ trước (bản cài đang chạy, chủ tự đặt) KHÔNG ghi vào danh sách — hẹn giờ không bao giờ gỡ luật cũ.
them_luat() {
  local loai="$1" a ghi=() bo=0; shift
  for a in "$@"; do   # "ufw delete" nhận luật không kèm ghi chú: bỏ "comment <chữ>" khi ghi danh sách
    if [ "$bo" = 1 ]; then bo=0; continue; fi
    if [ "$a" = comment ]; then bo=1; continue; fi
    ghi+=("$a")
  done
  co_luat "${ghi[@]}" && return 0
  ufw "$@" >/dev/null || return 1
  printf '%s %s\n' "$loai" "${ghi[*]}" >> "$ETC/ufw-them.list"
}
# G144 B6: gỡ luật CŨ của bot mở cổng trang router $1 cho mọi mạng / một dải (bản ≤ 3.12.0, ghi chú "jeistu"); luật của chủ giữ nguyên.
go_router_cu() {
  local p="$1" d g=0
  while IFS= read -r d; do
    case "$d" in *"comment 'jeistu'"*) ;; *) continue ;; esac
    d="$(printf '%s' "$d" | sed -E "s/ comment '[^']*'\$//")"
    grep -Eq "(^| )(${p}/tcp|port ${p})( |$)" <<< "$d" || continue
    # shellcheck disable=SC2086
    ufw delete ${d#ufw } >/dev/null 2>&1 && g=1
  done < <(ufw show added 2>/dev/null)
  [ "$g" = 0 ] || vang "đã gỡ luật cũ mở cổng trang router $p ra ngoài Tailscale"
}
tuong_lua() {
  buoc "Tường lửa"
  local ports p from="" co
  ports="$( { sshd -T 2>/dev/null | awk '$1=="port"{print $2}'; ss -tnpH state established 2>/dev/null | awk '/sshd/ {split($3,a,":"); print a[length(a)]}'; } | sort -un)"
  [ -n "$ports" ] || ports=22
  [ -r "$ETC/ufw-from" ] && from="$(tr -d ' \n' < "$ETC/ufw-from")"
  : > "$ETC/ufw-them.list"
  # G144 B4: KHÔNG bao giờ "ufw --force reset" (trước đây: máy có ufw đang tắt bị xoá luật SSH chỉ-qua-Tailscale của chủ và mở 22 mọi
  # mạng, gmktec 21/11). Máy đang tắt ufw: chỉ đặt mặc định chặn vào / cho ra; luật sẵn có GIỮ NGUYÊN.
  if ! ufw status 2>/dev/null | grep '^Status: active' >/dev/null; then
    ufw default deny incoming >/dev/null; ufw default allow outgoing >/dev/null
  fi
  local ssh_chu=""
  for p in $ports; do
    co="$(luat_ssh "$p")"
    if [ "$co" = all ]; then ssh_chu="${ssh_chu:+$ssh_chu, }$p (luật sẵn có)"; continue; fi
    if [ -n "$co" ] && ! ssh_khong_phu "$p" "$co"; then ssh_chu="${ssh_chu:+$ssh_chu, }$p (giữ luật sẵn có)"; continue; fi
    # Chưa có luật nào cho SSH (mặc định như trước: mở SSH), hoặc luật sẵn có không phủ đường đang vào → thêm, không mất đường vào.
    them_luat ssh allow "$p/tcp" comment "SSH"
    if [ -n "$co" ]; then vang "phiên SSH đang vào không nằm trong luật SSH sẵn có (Tailscale / địa chỉ được phép): mở thêm SSH $p cho mọi mạng để không mất đường vào (luật cũ giữ nguyên)"; fi
    ssh_chu="${ssh_chu:+$ssh_chu, }$p"
  done
  # Cổng lấy từ sổ bản cài của ROOT (ban-cai.d, ghi lúc cài), không từ .env của user bot; kiểm dạng số + khoảng.
  local f k dash="" rt=""
  for f in "$ETC"/ban-cai.d/*.env; do
    [ -f "$f" ] || continue
    while IFS='=' read -r k p; do
      [ "$p" -ge 1024 ] && [ "$p" -le 65535 ] && [ "$p" != 20128 ] || continue
      # G144 B6: trang router chỉ nghe Tailscale + máy này → chỉ mở trên tailscale0 (như dashboard); máy chưa có Tailscale: không mở.
      if [ "$k" = ROUTER_FORWARD_PORT ]; then
        go_router_cu "$p"
        if co_tailscale; then them_luat bot allow in on tailscale0 to any port "$p" proto tcp comment "jeistu tailscale"; rt="${rt:+$rt, }$p (chỉ Tailscale)"; fi
        continue
      fi
      # G133 mục 3: cổng dashboard chỉ qua Tailscale (sổ bản cài DASHBOARD_LAN=0, chủ đổi ở Bảo trì → dashboard-lan.conf): chỉ tailscale0.
      # Máy CHƯA có Tailscale: dashboard vẫn nghe như cũ (nghe-dashboard.js) → mở như cũ, không thì không vào được trang thiết lập.
      if [ "$(lan_cong "$f" "$p")" = 0 ] && co_tailscale; then
        them_luat bot allow in on tailscale0 to any port "$p" proto tcp comment "jeistu tailscale"
        dash="${dash:+$dash, }$p (chỉ Tailscale)"; continue
      fi
      if [ -n "$from" ]; then them_luat bot allow from "$from" to any port "$p" proto tcp comment "jeistu"; else them_luat bot allow "$p/tcp" comment "jeistu"; fi
      dash="${dash:+$dash, }$p"
    done < <(sed -n -E 's/^(DASHBOARD_PORT|ROUTER_FORWARD_PORT)=([0-9]{4,5})$/\1=\2/p' "$f")
  done
  ufw --force enable >/dev/null
  # G144 B5: hẹn giờ KHÔNG còn tắt ufw (gmktec 21/11: trợ lý máy hỏng / chủ mở trang trễ → máy không tường lửa từ 12:07). Hết 10 phút mà
  # trang thiết lập chưa nối được trợ lý máy: chỉ HOÀN LẠI các luật của bot mà lượt cài này vừa thêm (ufw-them.list, trừ luật SSH —
  # không bao giờ bỏ đường vào); tường lửa vẫn bật, luật cũ của chủ giữ nguyên. Huỷ được bằng tay khi trợ lý máy hỏng.
  install -m 700 /dev/stdin "$ETC/ufw-hoan-lai.sh" <<'HOAN'
#!/bin/bash
# G144 B5: hoàn lại các luật ufw (trừ SSH) mà lượt cài vừa thêm; không tắt ufw.
set -u
L="${1:-/etc/jeistu/ufw-them.list}"
[ -r "$L" ] || exit 0
while read -r loai spec; do
  [ "$loai" = ssh ] && continue
  [ -n "$spec" ] || continue
  # shellcheck disable=SC2086
  ufw delete $spec >/dev/null 2>&1 || true
done < "$L"
logger -t jeistu-cai "hẹn giờ 10 phút: đã hoàn lại luật ufw của lượt cài (trừ SSH); ufw vẫn bật" 2>/dev/null || true
HOAN
  systemctl stop jeistu-ufw-hen-gio.timer >/dev/null 2>&1 || true
  xanh "ufw bật: SSH ${ssh_chu:-không đổi}${dash:+, dashboard $dash}${rt:+, trang router $rt}"
  if grep -qv '^ssh ' "$ETC/ufw-them.list" 2>/dev/null; then
    systemd-run --quiet --unit jeistu-ufw-hen-gio --on-active=10min /bin/bash "$ETC/ufw-hoan-lai.sh" "$ETC/ufw-them.list" 2>/dev/null || true
    echo "  Nếu 10 phút nữa chưa mở trang thiết lập: bộ cài HOÀN LẠI các cổng của bot vừa mở (tường lửa VẪN BẬT, SSH giữ nguyên)."
    echo "  Huỷ hẹn giờ này (kể cả khi trang thiết lập báo chưa nối được trợ lý máy):  sudo systemctl stop jeistu-ufw-hen-gio.timer"
  fi
}

# ============================================================================================================
main_flow() {
  if [ -n "$KENH" ]; then case "$KENH" in line|zalo|web) ;; *) dung "--kenh chỉ nhận line, zalo, web" ;; esac; fi
  [ -z "$THEM" ] || [[ "$THEM" =~ ^[a-z0-9][a-z0-9-]{0,20}$ ]] || dung "--them: tên chỉ gồm a-z 0-9 -"
  if [ -s "$TT" ] && da_xong xong && [ -z "$THEM" ] && [ -z "$KHOI_PHUC" ] && [ "$CHECK" = 0 ]; then
    buoc "Máy đã có bot ($(ls "$ETC/ban-cai.d" 2>/dev/null | sed 's/\.env$//' | tr '\n' ' '))"
    local c=""
    [ -r /dev/tty ] && read -r -p "Chọn: 1 = cập nhật, 2 = thêm tài khoản, 3 = sửa lỗi cài (chạy lại các chặng), Enter = thoát: " c < /dev/tty
    case "$c" in
      1) exec bash "$LIBDIR/cap-nhat.sh" chay ;;
      2) read -r -p "Tên bản cài thêm (a-z 0-9 -): " THEM < /dev/tty; [ -n "$KENH" ] || read -r -p "Kênh (line / zalo / web): " KENH < /dev/tty
         [[ "$THEM" =~ ^[a-z0-9][a-z0-9-]{0,20}$ ]] || dung "tên chỉ gồm a-z 0-9 -"
         case "$KENH" in line|zalo|web) ;; *) dung "kênh chỉ nhận line, zalo, web" ;; esac ;;
      3) jq '.xong = ["kiem"]' "$TT" > "$TT.moi" && mv "$TT.moi" "$TT" ;;
      *) return 0 ;;
    esac
  fi
  [ -s "$TT" ] && ! da_xong xong && buoc "Làm tiếp lần cài trước: đã xong $(tien_do) chặng"

  # BỔ SUNG 2: khôi phục — kiểm tham số TRƯỚC khi đổi gì trên máy (khoá đọc được, không --them, máy chưa có bot).
  if [ -n "$KHOI_PHUC" ]; then
    [ -f "$KHOI_PHUC" ] && [ -r "$KP_KHOA" ] || dung "--khoi-phuc <bản .tar.age> cần --khoa <tệp khoá age của chủ> (cả hai phải đọc được)"
    # --them <tên> --khoi-phuc: bản cài THỨ HAI từ bản sao lưu của chính bản đó (vd bản Web) — router dùng chung KHÔNG bị ghi đè, bản cài
    # nhận khoá router mới (cap-khoa); thư mục mở gói + dấu chặng riêng theo tên bản cài.
    KP_DIR="$STATE/khoi-phuc-cli${THEM:+-$THEM}"
    [ -z "$THEM" ] || { [ -z "$KP_ROUTER" ] && [ -z "$KP_KHOA_ROUTER" ]; } || dung "--them dùng router chung của máy: không nhận --router / --khoa-router"
    { [ -z "$KP_ROUTER" ] || [ -f "$KP_ROUTER" ]; } && { [ -z "$KP_KHOA_ROUTER" ] || [ -r "$KP_KHOA_ROUTER" ]; } || dung "--router / --khoa-router: tệp không đọc được"
    [ -n "$THEM" ] || { { [ -s "$TT" ] && da_xong bot; } && ! [ -d "$KP_DIR" ] && dung "máy đã cài bot: khôi phục trên máy mới, thêm bản cài bằng --them <tên> --khoi-phuc, hoặc dùng trang thiết lập › Khôi phục"; } || true
  fi
  kiem_may
  [ "$CHECK" = 1 ] && { xanh "chỉ kiểm (--check): không đổi gì"; return 0; }
  # Ubuntu cài mới không có jq: tệp trạng thái (làm tiếp khi chạy lại) cần nó ngay từ đây.
  command -v jq >/dev/null || { apt_capnhat && apt_cai jq; }
  danh_dau kiem
  if [ -z "$KENH" ]; then
    KENH="$(jq -r '.kenh // ""' "$TT")"
    if [ -z "$KENH" ]; then
      [ -r /dev/tty ] || dung "thiếu --kenh line|zalo|web"
      read -r -p "Kênh của bot (line / zalo / web) [line]: " KENH < /dev/tty; KENH="${KENH:-line}"
      case "$KENH" in line|zalo|web) ;; *) dung "kênh chỉ nhận line, zalo, web" ;; esac
    fi
  fi
  # --them chỉ cho KÊNH KHÁC: hai bản cài cùng kênh trùng cổng / thư mục Hermes mặc định (thử máy BỔ SUNG 2: web1 rồi web2 → cổng
  # 4280 đã có). Thêm tài khoản cùng kênh: dashboard › Tài khoản › Thêm tài khoản (scripts/instance.js, cổng / thư mục riêng).
  if [ -n "$THEM" ] && [ ! -f "$ETC/ban-cai.d/$THEM.env" ]; then
    local fk
    for fk in "$ETC"/ban-cai.d/*.env; do
      [ -f "$fk" ] && grep -qx "KENH=$KENH" "$fk" && dung "máy đã có bản cài kênh $KENH ($(basename "$fk" .env)): thêm tài khoản cùng kênh ở dashboard › Tài khoản › Thêm tài khoản; --them dùng cho kênh khác"
    done
  fi
  jq --arg k "$KENH" '.kenh = $k' "$TT" > "$TT.moi" && mv "$TT.moi" "$TT"
  install -d -m 700 "$ETC"; chmod 755 "$ETC"
  hoi_token "$ETC/github-token" "Dán token ĐỌC MÃ (GitHub fine-grained, Contents: Read) rồi Enter" "${JEISTU_TOKEN_MA_FILE:-}"
  hoi_token "$ETC/ghcr-token" "Dán token ĐỌC IMAGE (GitHub classic, read:packages) rồi Enter" "${JEISTU_TOKEN_ANH_FILE:-}"

  da_xong nen || { nen_may; danh_dau nen; }
  [ -z "$KHOI_PHUC" ] || mo_ban_sao_luu
  ky_va_danh_sach; danh_dau ky
  lay_ma; danh_dau ma
  bash "$ROOT_MA/deploy/ubuntu/tro-ly-cai.sh" --tu "$ROOT_MA" --nguoi-dung "$SVC_USER" >/dev/null || dung "cài trợ lý máy không được"
  # Dashboard (nhóm jeistu-tro-ly) đọc trạng thái cập nhật / bản đang chạy ở đây; không có bí mật trong thư mục này.
  chgrp jeistu-tro-ly "$STATE" && chmod 750 "$STATE"
  install -m 640 -g jeistu-tro-ly "$REL" "$STATE/dang-chay.json"; danh_dau tro-ly
  [ -z "$KHOI_PHUC" ] || kiem_ban_sao_luu
  if [ -n "$THEM" ] || ! da_xong router; then router; danh_dau router; fi
  cai_bot; danh_dau bot
  if [ -n "$KHOI_PHUC" ] && ! da_xong "khoi-phuc${THEM:+-$THEM}"; then
    buoc "Đổ dữ liệu từ bản sao lưu (bot, bộ nhớ, Việc, lịch, add-on, trí nhớ dài hạn)"
    local giu=(); [ -z "$THEM" ] || giu=(--giu-khoa-router-moi)
    bash "$LIBDIR/khoi-phuc.sh" bot --tu "$KP_DIR" --ban "${THEM:-chinh}" ${giu[@]+"${giu[@]}"} || dung "đổ dữ liệu bot hỏng (xem /var/log/jeistu-khoi-phuc.log); chạy lại lệnh để làm tiếp"
    danh_dau "khoi-phuc${THEM:+-$THEM}"; rm -rf "$KP_DIR"; xanh "đã khôi phục dữ liệu bot"
  fi
  tuong_lua; danh_dau tuong-lua
  danh_dau xong
  if [ -n "$KHOI_PHUC" ]; then
    printf '\n\033[32m✔ Đã cài và khôi phục từ bản sao lưu.\033[0m Mở dashboard (cổng như máy cũ) và đăng nhập bằng TÀI KHOẢN DASHBOARD CŨ;\n'
    printf '  kênh cần đăng nhập lại thì trang Tài khoản của kênh chỉ cách. Mật khẩu trang router: mật khẩu cũ. Tắt hẳn máy cũ (không để hai máy chạy một phiên).\n'
    return 0
  fi
  local link
  link="$(sudo -H -u "$SVC_USER" env XDG_RUNTIME_DIR="/run/user/$(id -u "$SVC_USER")" bash -c 'cd "$1" && npm run -s dashboard:setup-link' _ "$BOT_DIR" 2>/dev/null | tail -n 1)"
  printf '\n\033[32m✔ Cài xong. Mở đường link này trên trình duyệt (dùng một lần, trong 24 giờ):\033[0m\n\n    %s\n\n' "${link:-(chưa tạo được link: sudo -u $SVC_USER bash -c 'cd $BOT_DIR && npm run dashboard:setup-link')}"
}
main_flow
}
main "$@"
