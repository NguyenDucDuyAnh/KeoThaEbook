#!/usr/bin/env bash
#
# Kéo Thả Ebook v1.7 cho Linux và macOS: chuyển sách sang AZW3 bằng Calibre
# rồi chép vào Kindle qua cáp USB.
#
# Bản quyền (c) 2026 Nguyễn Đức Duy Anh. Điều khoản: xem LICENSE.txt.
# Công cụ độc lập, không liên kết với Amazon. Kindle là nhãn hiệu của Amazon.com, Inc.
# Calibre (GPL v3) do người dùng tự cài. Tool KHÔNG gỡ DRM.
#
# Phải chạy được trên bash 3.2 (bản có sẵn trong macOS): không dùng mapfile,
# mảng kết hợp (declare -A), ${x,,} hay "read -t" số lẻ.

VERSION='1.7'
TOOL_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LOG_FILE="$TOOL_DIR/KeoThaEbook.log"
CALIBRE_SAVED="$TOOL_DIR/calibre-path.txt"
HELPER="$TOOL_DIR/KeoThaEbook-sach.py"   # xếp sách và ghép câu PDF, chạy bằng Python của Calibre
BIG_PDF_BYTES=$((5 * 1024 * 1024))

# Thứ tự ưu tiên: định dạng đứng trước cho chất lượng AZW3 tốt hơn.
ALL_FORMATS='azw3 epub docx odt doc fb2 fbz htmlz html htm xhtml rtf mobi azw prc azw4 lit lrf pdb pml rb snb tcr chm md markdown txtz txt cbz cbr cb7 cbc djvu pdf'
# Kindle đọc trực tiếp những loại này khi chép qua cáp.
KINDLE_NATIVE=' azw3 pdf txt mobi prc azw azw4 '

SOURCES=(); EXCLUDES=(); FORMATS=''; KINDLE=''; CALIBRE=''; PROFILE='kindle_pw3'
NO_SPLIT=0; INCLUDE_SHORT=0; OLD_PDF=0; KO_DIR=''; CALIBRE_DEBUG=''
FORCE=0; REMOVE_ORIGINAL=0; DRY_RUN=0; PAUSE=''
WORK=''; CALIBRE_PID=''; STOP=0; OK_TOTAL=0; FAIL_TOTAL=0; IS_MAC=0
[ "$(uname -s)" = Darwin ] && IS_MAC=1

if [ -t 1 ]; then
    C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_CYAN=$'\033[36m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_CYAN=''; C_DIM=''; C_OFF=''
fi
say() { printf '%s%s%s\n' "$1" "$2" "$C_OFF"; }

usage() {
    cat <<'EOF'
Cách dùng: ./KeoThaEbook.sh [tuỳ chọn] [file hoặc thư mục sách...]

Không truyền gì: chuyển những file trên Kindle mà Kindle không đọc được,
sau đó cho kéo thả sách vào cửa sổ.

  --kindle THƯ_MỤC      Chỗ Kindle được gắn vào, ví dụ /Volumes/Kindle
  --calibre ĐƯỜNG_DẪN   File ebook-convert hoặc thư mục Calibre
  --formats epub,docx   Chỉ chuyển các định dạng này
  --exclude 'MẪU'       Bỏ qua file có tên khớp mẫu, ví dụ '*MAU*' (dùng nhiều lần được)
  --profile TÊN         Đời máy theo Calibre (mặc định kindle_pw3)
  --no-split            Chép hết vào documents, kể cả khi Kindle có KOReader
  --include-short       Thả thư mục: chép cả tài liệu ngắn (mặc định bỏ qua)
  --old-pdf             Chuyển PDF theo cách của v1.6, không ghép lại câu văn
  --force               Chuyển lại cả sách đã có trên Kindle
  --remove-original     Xoá file gốc trên Kindle đã có bản AZW3 (xoá là mất hẳn)
  --dry-run             Chỉ xem trước, không chuyển và không xoá gì
  --pause               Giữ cửa sổ mở để kéo thả thêm sách
  --version, --help
EOF
}

wait_enter() { [ "$PAUSE" = 1 ] && { printf '\n'; read -r -p 'Nhấn Enter để đóng ' _; }; }
die() { printf '\n'; say "$C_RED" "LỖI: $1"; wait_enter; exit 1; }
log_line() { printf '%s\n' "$1" 2>/dev/null >>"$LOG_FILE"; } 2>/dev/null
now() { date '+%Y-%m-%dT%H:%M:%S'; }

# ---------------------------------------------------------------- Đồng hồ
fmt_clock() {
    if [ "$1" -ge 3600 ]; then printf '%d:%02d:%02d' $(($1 / 3600)) $(($1 % 3600 / 60)) $(($1 % 60))
    else printf '%02d:%02d' $(($1 / 60)) $(($1 % 60)); fi
}
fmt_duration() {
    if [ "$1" -ge 3600 ]; then printf '%d giờ %d phút %d giây' $(($1 / 3600)) $(($1 % 3600 / 60)) $(($1 % 60))
    elif [ "$1" -ge 60 ]; then printf '%d phút %d giây' $(($1 / 60)) $(($1 % 60))
    elif [ "$1" -lt 1 ]; then printf '1 giây'
    else printf '%d giây' "$1"; fi
}
# Dòng trạng thái tự ghi đè lên chính nó; chuỗi rỗng = xoá dòng.
status() { [ -t 1 ] && printf '\r\033[K%s%s%s' "$C_CYAN" "$1" "$C_OFF"; return 0; }

# ---------------------------------------------------------------- Dừng và dọn dẹp
kill_tree() {
    local child
    if command -v pgrep >/dev/null 2>&1; then
        for child in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$child"; done
    fi
    kill -TERM "$1" 2>/dev/null
}
stop_calibre() {
    [ -n "$CALIBRE_PID" ] || return 0
    kill_tree "$CALIBRE_PID"
    wait "$CALIBRE_PID" 2>/dev/null
    CALIBRE_PID=''
}
cleanup() {
    stop_calibre
    [ -n "$WORK" ] && rm -rf "$WORK"
    WORK=''
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 143' TERM

# Chờ khoảng 1 giây, đồng thời canh phím Q / Esc. Ctrl+C được trap INT lo.
poll_stop() {
    local key='' rest=''
    if [ -t 0 ]; then
        IFS= read -rsn1 -t 1 key
        case "$key" in
            q|Q) STOP=1 ;;
            $'\033')
                # Phím mũi tên cũng bắt đầu bằng Esc nhưng có thêm ký tự theo sau: bỏ qua
                IFS= read -rsn1 -t 1 rest
                if [ -z "$rest" ]; then STOP=1; else IFS= read -rsn1 -t 1 rest; fi ;;
        esac
    else
        sleep 1
    fi
}

# ---------------------------------------------------------------- Tìm Calibre và Kindle
test_calibre() { [ -f "$1" ] && [ -x "$1" ] && "$1" --version </dev/null 2>/dev/null | grep -qi calibre; }

# Nhận file ebook-convert, thư mục Calibre hoặc calibre.app; in ra đường dẫn ebook-convert.
resolve_calibre() {
    local p="$1" c
    for c in "$p" "$p/ebook-convert" "$p/Contents/MacOS/ebook-convert" "$p/calibre/ebook-convert" \
             "$p/calibre.app/Contents/MacOS/ebook-convert" "$(dirname "$p")/ebook-convert"; do
        if [ "$(basename "$c")" = ebook-convert ] && test_calibre "$c"; then printf '%s\n' "$c"; return 0; fi
    done
    return 1
}
find_calibre() {
    local c saved=''
    [ -f "$CALIBRE_SAVED" ] && saved=$(head -n 1 "$CALIBRE_SAVED" | tr -d '\r')
    for c in "$saved" "$(command -v ebook-convert 2>/dev/null)" \
             /Applications/calibre.app/Contents/MacOS/ebook-convert \
             "$HOME/Applications/calibre.app/Contents/MacOS/ebook-convert" \
             /opt/calibre/ebook-convert "$HOME/calibre-bin/calibre/ebook-convert" \
             /usr/bin/ebook-convert /usr/local/bin/ebook-convert; do
        if [ -n "$c" ] && test_calibre "$c"; then printf '%s\n' "$c"; return 0; fi
    done
    return 1
}
request_calibre() {
    local line
    [ -t 0 ] || return 1
    while :; do
        printf '\n' >&2
        say "$C_YELLOW" 'KHÔNG TÌM THẤY CALIBRE (phần mềm tool dùng để chuyển sách).' >&2
        echo '  * Chưa có: tải ở https://calibre-ebook.com/download, cài xong chạy lại tool.' >&2
        echo '  * Đã có: KÉO THẢ calibre.app hoặc thư mục Calibre vào đây rồi bấm Enter.' >&2
        IFS= read -e -r -p 'Hoặc bấm Enter luôn để thoát: ' line || return 1
        split_paths "$line"
        [ ${#PATHS[@]} -gt 0 ] || return 1
        resolve_calibre "${PATHS[0]}" && return 0
        say "$C_RED" 'Ở đó không có Calibre chạy được. Thử lại nhé.' >&2
    done
}
find_kindle() {
    local d
    for d in /Volumes/* "/run/media/${USER:-$(id -un)}"/* "/media/${USER:-$(id -un)}"/* /media/* /mnt/*; do
        if [ -d "$d/documents" ] && [ -d "$d/system" ]; then printf '%s\n' "$d"; return 0; fi
    done
    return 1
}

# Thư mục sách của KOReader (theo cài đặt trên máy); không có KOReader thì trả về 1.
find_koreader() {
    local ko="${1%/}/koreader" home
    [ -d "$ko" ] || return 1
    home=$(sed -n 's|^[[:space:]]*\["home_dir"\][[:space:]]*=[[:space:]]*"/mnt/us/\([^"]*\)".*|\1|p' "$ko/settings.reader.lua" 2>/dev/null | head -n 1)
    home="${home%/}"
    if [ -n "$home" ]; then printf '%s\n' "${1%/}/$home"; else printf '%s\n' "$ko/books"; fi
}

# ---------------------------------------------------------------- Đường dẫn kéo thả
# Terminal dán đường dẫn kiểu: '/a b/c.pdf' "/a b/c.pdf" /a\ b/c.pdf hoặc file:///a%20b/c.pdf
# Tự tách từng ký tự, KHÔNG dùng eval để tên file lạ không chạy được thành lệnh.
split_paths() {
    local line="$1" cur='' quote='' has=0 i ch n
    PATHS=()
    # Bỏ khoảng trắng hai đầu
    line="${line#"${line%%[![:space:]]*}"}"
    n="${line%"${line##*[![:space:]]}"}"
    if [ -n "$n" ] && [ -e "$n" ]; then PATHS=("$n"); return 0; fi
    for ((i = 0; i < ${#line}; i++)); do
        ch="${line:i:1}"
        if [ "$quote" = "'" ]; then
            if [ "$ch" = "'" ]; then quote=''; else cur="$cur$ch"; fi
        elif [ "$ch" = "\\" ]; then
            i=$((i + 1)); cur="$cur${line:i:1}"; has=1
        elif [ "$quote" = '"' ]; then
            if [ "$ch" = '"' ]; then quote=''; else cur="$cur$ch"; fi
        elif [ "$ch" = "'" ] || [ "$ch" = '"' ]; then
            quote="$ch"; has=1
        elif [ "$ch" = ' ' ] || [ "$ch" = $'\t' ]; then
            if [ $has = 1 ]; then PATHS+=("$cur"); cur=''; has=0; fi
        else
            cur="$cur$ch"; has=1
        fi
    done
    [ $has = 1 ] && PATHS+=("$cur")
    for ((i = 0; i < ${#PATHS[@]}; i++)); do
        case "${PATHS[i]}" in
            file://*)
                cur="${PATHS[i]#file://}"
                cur="${cur//\\/\\\\}"
                PATHS[i]=$(printf '%b' "${cur//%/\\x}") ;;
        esac
    done
    return 0
}

# ---------------------------------------------------------------- Chuyển sách
file_ext() {
    local n; n=$(basename "$1")
    case "$n" in *.*) printf '%s' "${n##*.}" | tr '[:upper:]' '[:lower:]' ;; esac
}
file_base() { local n; n=$(basename "$1"); printf '%s' "${n%.*}"; }
rank_of() {
    local i=10 f
    for f in $ALL_FORMATS; do [ "$f" = "$1" ] && { printf '%d' "$i"; return 0; }; i=$((i + 1)); done
    return 1
}
is_excluded() {
    local p
    # shellcheck disable=SC2254  # cố ý so khớp theo mẫu
    for p in ${EXCLUDES[@]+"${EXCLUDES[@]}"}; do case "$1" in $p) return 0 ;; esac; done
    return 1
}
# .doc (Word cũ): macOS có sẵn textutil, máy khác dùng LibreOffice nếu có.
doc_to_docx() {
    local soffice
    if command -v textutil >/dev/null 2>&1; then
        textutil -convert docx -output "$2" "$1" >/dev/null 2>&1 && [ -s "$2" ] && return 0
    fi
    soffice=$(command -v soffice || command -v libreoffice) || return 1
    mkdir -p "$WORK/doc" && cat "$1" >"$WORK/doc/in.doc" &&
        "$soffice" --headless --convert-to docx --outdir "$WORK/doc" "$WORK/doc/in.doc" </dev/null >/dev/null 2>&1 &&
        mv -f "$WORK/doc/in.docx" "$2"
}

# Chạy một chương trình của Calibre ở nền, hiện đồng hồ và phần trăm, canh phím dừng. Trả về mã thoát.
run_bg() {   # nhãn, file log, lúc bắt đầu, lệnh...
    local label="$1" log="$2" began="$3" pct line code; shift 3
    "$@" </dev/null >"$log" 2>&1 &
    CALIBRE_PID=$!
    while kill -0 "$CALIBRE_PID" 2>/dev/null; do
        # Calibre in ra các dòng kiểu "34% Running transforms on e-book..."
        pct=$(LC_ALL=C grep -aoE '^[0-9]{1,3}% ' "$log" 2>/dev/null | tail -n 1)
        line="  $label... $(fmt_clock $((SECONDS - began)))"
        [ -n "$pct" ] && line="$line | ${pct% }"
        status "$line"
        poll_stop
        if [ $STOP = 1 ]; then stop_calibre; status ''; return 0; fi
    done
    wait "$CALIBRE_PID"; code=$?
    CALIBRE_PID=''
    status ''
    return $code
}

fail_book() {   # tên, lý do, giây
    FAILED+=("$1")
    say "$C_RED" "  LỖI sau $(fmt_duration "$3"): $2"
    log_line "$(now) | LỖI | $1 | $(fmt_duration "$3") | $2"
}

# Hỏi KeoThaEbook-sach.py xem mỗi cuốn nên đi đâu, làm gì. Kết quả vào P_FILE, P_DEST, P_HOW, P_WHY.
# Không hỏi được thì chuyển hết như v1.6.
plan_books() {   # quét Kindle hay không
    local opts=() n=0 k f dest how why total
    P_FILE=(); P_DEST=(); P_HOW=(); P_WHY=()
    total=$(wc -l <"$WORK/todo" | tr -d ' ')
    [ "$total" -gt 0 ] || return 0
    : >"$WORK/plan"
    if [ -n "$CALIBRE_DEBUG" ]; then
        [ -n "$KO_DIR" ] && opts+=(--koreader)
        [ "$1" = 1 ] && opts+=(--quet)
        [ $INCLUDE_SHORT = 1 ] && opts+=(--ca-ngan)
        [ $OLD_PDF = 1 ] && opts+=(--pdf-cu)
        run_bg 'Đang xem từng cuốn' "$WORK/plan.log" $SECONDS "$CALIBRE_DEBUG" -e "$HELPER" -- xep "$WORK/todo" "$WORK/plan" ${opts[@]+"${opts[@]}"}
        [ $STOP = 1 ] && return 0
        if [ "$(wc -l <"$WORK/plan" | tr -d ' ')" != "$total" ]; then
            log_line "===== $(now) | xếp sách lỗi"; log_line "$(cat "$WORK/plan.log")"
            say "$C_YELLOW" 'Không xem trước được sách, sẽ chuyển hết sang AZW3 như bình thường.'
            : >"$WORK/plan"
        fi
    fi
    while IFS=$'\t' read -r k f <&3; do
        dest=kindle; how=azw3; why=''
        IFS=$'\t' read -r dest how why <&4 || { dest=kindle; how=azw3; why=''; }
        P_FILE[n]="$f"; P_DEST[n]="$dest"; P_HOW[n]="$how"; P_WHY[n]="$why"; n=$((n + 1))
    done 3<"$WORK/todo" 4<"$WORK/plan"
}
show_group() {   # tiêu đề, nơi đến, màu, số tên tối đa
    local i n=0 line
    for ((i = 0; i < ${#P_FILE[@]}; i++)); do [ "${P_DEST[i]}" = "$2" ] && n=$((n + 1)); done
    [ $n -gt 0 ] || return 0
    say "$3" "$1 $n cuốn"; n=0
    for ((i = 0; i < ${#P_FILE[@]}; i++)); do
        [ "${P_DEST[i]}" = "$2" ] || continue
        n=$((n + 1)); [ $n -le "$4" ] || continue
        line="  - $(basename "${P_FILE[i]}")"; [ -n "${P_WHY[i]}" ] && line="$line  (${P_WHY[i]})"
        say "$C_DIM" "$line"
    done
    [ $n -gt "$4" ] && say "$C_DIM" "  ... và $((n - $4)) cuốn nữa"
    return 0
}

run_batch() {   # các file/thư mục nguồn; không có = quét Kindle
    local scan=0 wanted='' f s ext base total=0 i=0 ok=0 began batch_began=$SECONDS name in out line n final partial code reason bytes took left removed=0 azw
    local TODO=() HOW=() DEST=() from_folder=0 shorts=0 answer kind how dest leaf dir to_ko=0; FAILED=(); STOP=0
    [ $# -eq 0 ] && scan=1

    if [ -n "$FORMATS" ]; then
        for f in $(printf '%s' "$FORMATS" | tr ',' ' ' | tr '[:upper:]' '[:lower:]'); do
            f="${f#.}"; rank_of "$f" >/dev/null || die "Định dạng không hỗ trợ: $f"
            wanted="$wanted $f"
        done
    else
        for f in $ALL_FORMATS; do
            if [ $scan = 1 ]; then case "$KINDLE_NATIVE" in *" $f "*) continue ;; esac; fi
            wanted="$wanted $f"
        done
    fi
    wanted="$wanted "

    WORK=$(mktemp -d "${TMPDIR:-/tmp}/keothaebook-XXXXXX") || die 'Không tạo được thư mục tạm.'
    if [ $scan = 1 ]; then
        echo 'Đang quét file trên Kindle mà Kindle không đọc được...'
        set -- "$DOCS"
    fi

    # Tên sách đã có bản AZW3 trên Kindle
    find "$DOCS" -type f -name '*.azw3' ! -name '._*' 2>/dev/null |
        while IFS= read -r f; do file_base "$f"; printf '\n'; done >"$WORK/existing"
    # Sách đã chép nguyên file: so cả đuôi file. Sách đã nằm bên KOReader cũng tính là có rồi.
    : >"$WORK/files"
    if [ $scan = 0 ]; then
        find "$DOCS" -type f ! -name '._*' 2>/dev/null | sed 's|.*/||' >"$WORK/files"
        if [ -n "$KO_DIR" ] && [ -d "$KO_DIR" ]; then
            find "$KO_DIR" -type f ! -name '._*' 2>/dev/null | sed 's|.*/||' >"$WORK/ko"
            cat "$WORK/ko" >>"$WORK/files"
            sed -n -E 's/\.(epub|azw3|azw|mobi)$//p' "$WORK/ko" >>"$WORK/existing"
        fi
    fi

    # Gom file, mỗi dòng: thứ-tự-ưu-tiên <tab> D (từ thư mục) hoặc F (thả lẻ) <tab> đường dẫn
    for s in "$@"; do
        if [ ! -e "$s" ]; then say "$C_YELLOW" "Bỏ qua, không tìm thấy: $s" >&2; continue; fi
        case "$s" in /*) ;; *) s="$PWD/$s" ;; esac
        kind=F; [ -d "$s" ] && [ $scan = 0 ] && kind=D
        if [ -d "$s" ]; then find "${s%/}/" -type f 2>/dev/null; else printf '%s\n' "$s"; fi |
            while IFS= read -r f; do
                case "$(basename "$f")" in '._'*|'~$'*) continue ;; esac   # file rác của macOS / Word
                ext=$(file_ext "$f")
                case "$wanted" in
                    *" $ext "*) [ -n "$ext" ] && printf '%s\t%s\t%s\n' "$(rank_of "$ext")" "$kind" "$f" ;;
                    *) [ -d "$s" ] || say "$C_YELLOW" "Bỏ qua, định dạng không hỗ trợ: $(basename "$f")" >&2 ;;
                esac
            done
    done | LC_ALL=C sort -u >"$WORK/found"

    # Lọc: loại trừ, trùng tên (giữ định dạng tốt nhất), đã có trên Kindle
    : >"$WORK/seen"; : >"$WORK/todo"
    while IFS=$'\t' read -r _ kind f; do
        total=$((total + 1)); name=$(basename "$f"); base=$(file_base "$f")
        if is_excluded "$name"; then say "$C_DIM" "  - Loại trừ: $name"; continue; fi
        if grep -Fxq -e "$base" "$WORK/seen"; then say "$C_DIM" "  - Trùng tên, đã có bản tốt hơn: $name"; continue; fi
        printf '%s\n' "$base" >>"$WORK/seen"
        if [ $FORCE = 0 ] && { [ -e "$DOCS/$base.azw3" ] || grep -Fxq -e "$base" "$WORK/existing" || grep -Fxq -e "$name" "$WORK/files"; }; then
            say "$C_DIM" "  - Đã có trên Kindle, bỏ qua: $name"; continue
        fi
        printf '%s\t%s\n' "$kind" "$f" >>"$WORK/todo"
        [ "$kind" = D ] && from_folder=1
    done <"$WORK/found"
    LC_ALL=C sort -t "$(printf '\t')" -k 2 "$WORK/todo" >"$WORK/todo2" && mv -f "$WORK/todo2" "$WORK/todo"
    n=$(wc -l <"$WORK/todo" | tr -d ' ')

    if [ $scan = 1 ] && [ "$n" -eq 0 ]; then
        say "$C_CYAN" 'Trên Kindle không có file nào cần chuyển.'
    else
        say "$C_CYAN" "Tìm thấy $total file, cần chép $n."
    fi

    # Xếp sách: cuốn nào chép thẳng, cuốn nào chuyển, để ở đâu
    trap 'STOP=1' INT
    plan_books $scan
    trap - INT
    if [ $STOP = 1 ]; then
        say "$C_YELLOW" '===> ĐÃ DỪNG, chưa chép gì.'; rm -rf "$WORK"; WORK=''; return 0
    fi
    for ((i = 0; i < ${#P_FILE[@]}; i++)); do
        [ "${P_DEST[i]}" = ngan ] && shorts=$((shorts + 1))
        [ "${P_DEST[i]}" = bo ] || continue
        name=$(basename "${P_FILE[i]}"); say "$C_YELLOW" "  - Bỏ qua: $name: ${P_WHY[i]}"
        log_line "$(now) | BỎ QUA | $name | ${P_WHY[i]}"
    done
    if [ -n "$KO_DIR" ] || [ $from_folder = 1 ]; then
        printf '\n'
        show_group 'Đọc bằng Kindle (documents):' kindle "$C_CYAN" 12
        show_group "Đọc bằng KOReader ($(basename "${KO_DIR:-koreader}")):" koreader "$C_CYAN" 12
        show_group 'Không chép vì ngắn, giống giấy tờ hơn là sách:' ngan "$C_YELLOW" 6
    fi
    if [ $from_folder = 1 ] && [ "$PAUSE" = 1 ] && [ $DRY_RUN = 0 ] && [ -t 0 ]; then
        line='Bấm Enter để bắt đầu'; [ $shorts -gt 0 ] && line="$line, gõ T để chép cả tài liệu ngắn"
        answer=k; IFS= read -r -p "$line, gõ K để thôi: " answer || answer=k
        case "$answer" in
            k|K) P_FILE=() ;;
            t|T) for ((i = 0; i < ${#P_FILE[@]}; i++)); do [ "${P_DEST[i]}" = ngan ] && P_DEST[i]=kindle; done ;;
        esac
    elif [ $shorts -gt 0 ]; then
        say "$C_DIM" '(Muốn chép cả tài liệu ngắn thì thêm --include-short.)'
    fi
    for ((i = 0; i < ${#P_FILE[@]}; i++)); do
        case "${P_DEST[i]}" in kindle|koreader) TODO+=("${P_FILE[i]}"); HOW+=("${P_HOW[i]}"); DEST+=("${P_DEST[i]}") ;; esac
    done
    i=0
    [ ${#TODO[@]} -gt 0 ] && [ $DRY_RUN = 0 ] && say "$C_DIM" '(Muốn dừng giữa chừng: bấm Q, Esc hoặc Ctrl+C)'

    trap 'STOP=1' INT
    for f in ${TODO[@]+"${TODO[@]}"}; do
        [ $STOP = 1 ] && break
        how="${HOW[i]}"; dest="${DEST[i]}"; i=$((i + 1)); name=$(basename "$f"); base=$(file_base "$f"); ext=$(file_ext "$f"); began=$SECONDS
        echo "[$i/${#TODO[@]}] $name"
        if [ $DRY_RUN = 1 ]; then
            if [ "$how" = chep ]; then echo '  (xem trước) Sẽ chép nguyên file vào Kindle'
            else echo '  (xem trước) Sẽ chuyển sang AZW3 và chép vào Kindle'; fi
            continue
        fi
        bytes=$(wc -c <"$f" | tr -d ' ')
        if [ "$ext" = pdf ] && [ "$how" != chep ] && [ "${bytes:-0}" -ge $BIG_PDF_BYTES ]; then
            say "$C_YELLOW" "  PDF nặng ($((bytes / 1048576)) MB): có thể mất vài phút, % có lúc đứng yên khá lâu. Cứ để chạy nhé."
        fi
        in="$f"; out="$WORK/book-$i.azw3"; leaf="$base.azw3"; code=0
        if [ "$how" = chep ]; then out="$f"; leaf="$name"
        elif [ "$ext" = doc ]; then
            in="$WORK/$base.docx"
            if ! doc_to_docx "$f" "$in"; then
                fail_book "$name" 'File .doc cần LibreOffice để đọc (hoặc tự lưu lại thành .docx).' $((SECONDS - began)); continue
            fi
        fi
        if [ "$how" = pdf ]; then
            # PDF có chữ: ghép lại câu văn, bỏ số trang... rồi mới đưa cho Calibre
            dir="$WORK/pdf-$i"; mkdir -p "$dir"
            run_bg 'Đang ghép lại câu văn' "$WORK/pdf.log" "$began" "$CALIBRE_DEBUG" -e "$HELPER" -- pdf "$f" "$dir" "$base"; code=$?
            if [ $STOP = 0 ] && [ $code -eq 0 ] && [ -s "$dir/sach.html" ]; then in="$dir/sach.html"
            elif [ $STOP = 0 ]; then
                say "$C_DIM" '  PDF này không ghép lại câu được, dùng cách chuyển thường.'
                log_line "===== $(now) | ghép PDF lỗi | $f | exit $code"; log_line "$(cat "$WORK/pdf.log")"
            fi
        fi
        if [ $STOP = 0 ] && [ "$how" != chep ]; then
            set -- "$CALIBRE" "$in" "$out" --output-profile "$PROFILE"
            if [ "$in" != "$f" ] && [ "$how" = pdf ]; then
                set -- "$@" --chapter '//h:h2' --level1-toc '//h:h2' --level2-toc '//h:h3'
                [ -s "$dir/bia.jpg" ] && set -- "$@" --cover "$dir/bia.jpg"
            elif [ "$ext" = pdf ]; then set -- "$@" --enable-heuristics; fi
            run_bg 'Đang chuyển' "$WORK/calibre.log" "$began" "$@"; code=$?
        fi
        if [ $STOP = 1 ]; then say "$C_YELLOW" '  Đã dừng, cuốn này chưa được chép.'; break; fi
        if [ $code -ne 0 ] || [ ! -s "$out" ]; then
            log_line "===== $(now) | $f | exit $code"
            log_line "$(cat "$WORK/calibre.log")"
            if grep -q DRM "$WORK/calibre.log"; then
                reason='Sách có DRM (khoá bản quyền của cửa hàng): tool không hỗ trợ, bỏ qua.'
            else reason="Calibre lỗi (exit $code), xem KeoThaEbook.log"; fi
            fail_book "$name" "$reason" $((SECONDS - began)); continue
        fi
        # Chép ra tên tạm rồi mới đổi tên, để bị tắt ngang thì Kindle không giữ file dở dang.
        # Dùng cat thay cho cp để macOS không tạo thêm file rác "._..." trên Kindle.
        status '  Đang chép vào Kindle...'
        dir="$DOCS"; [ "$dest" = koreader ] && { dir="$KO_DIR"; mkdir -p "$dir" 2>/dev/null; }
        final="$dir/$leaf"; partial="$final.stktmp"
        if cat "$out" 2>/dev/null >"$partial" && mv -f "$partial" "$final" 2>/dev/null; then
            status ''
            [ "$dest" = koreader ] && to_ko=$((to_ko + 1))
            ok=$((ok + 1)); OK_TOTAL=$((OK_TOTAL + 1)); took=$(fmt_duration $((SECONDS - began)))
            say "$C_GREEN" "  XONG ($took)"
            log_line "$(now) | XONG | $name | $took"
        else
            status ''; rm -f "$partial" 2>/dev/null
            fail_book "$name" 'Không chép được vào Kindle (hết chỗ, hoặc Kindle đã rút / chỉ cho đọc).' $((SECONDS - began))
        fi
        [ "$how" = chep ] || rm -f "$out"
        rm -rf "$WORK/pdf-$i"
    done
    trap - INT
    [ $ok -gt 0 ] && { status '  Đang ghi nốt dữ liệu xuống Kindle...'; sync; status ''; }

    # Xoá file gốc trùng trên Kindle (tuỳ chọn)
    if [ $REMOVE_ORIGINAL = 1 ] && [ $STOP = 0 ]; then
        while IFS= read -r f; do
            ext=$(file_ext "$f"); [ -n "$ext" ] || continue
            case "$wanted" in *" azw3 "*) [ "$ext" = azw3 ] && continue ;; esac   # không bao giờ xoá bản AZW3
            case "$wanted" in *" $ext "*) ;; *) continue ;; esac
            azw="$(dirname "$f")/$(file_base "$f").azw3"; [ -f "$azw" ] || azw="$DOCS/$(file_base "$f").azw3"
            [ -f "$azw" ] && [ "$(wc -c <"$azw" | tr -d ' ')" -gt 10240 ] || continue
            if [ $DRY_RUN = 1 ]; then echo "  (xem trước) Sẽ xoá vĩnh viễn: $f"
            else rm -f "$f" && removed=$((removed + 1)); fi
        done < <(find "$DOCS" -type f ! -name '._*' 2>/dev/null)
    fi

    # Tổng kết
    took=$(fmt_duration $((SECONDS - batch_began)))
    printf '\n'
    if [ $STOP = 1 ]; then
        left=$((${#TODO[@]} - ok - ${#FAILED[@]}))
        say "$C_YELLOW" "===> ĐÃ DỪNG: đã chép $ok cuốn, còn $left cuốn chưa chép."
        say "$C_YELLOW" "     Tổng thời gian: $took"
        say "$C_DIM" '     Lần sau kéo lại đúng các file đó, tool sẽ tự bỏ qua những cuốn đã chép.'
        log_line "$(now) | ĐÃ DỪNG | đã chép $ok, còn $left | $took"
    elif [ ${#TODO[@]} -gt 0 ] && [ $DRY_RUN = 0 ]; then
        if [ ${#FAILED[@]} -gt 0 ]; then s="$C_YELLOW"; else s="$C_GREEN"; fi
        say "$s" "===> XONG: đã chép $ok/${#TODO[@]} cuốn vào Kindle."
        say "$s" "     Tổng thời gian: $took"
    fi
    [ $REMOVE_ORIGINAL = 1 ] && echo "Đã xoá file gốc trùng: $removed"
    if [ ${#FAILED[@]} -gt 0 ]; then
        say "$C_RED" "Lỗi: ${#FAILED[@]} (chi tiết trong $LOG_FILE)"
        for f in "${FAILED[@]}"; do say "$C_RED" "  - $f"; done
        FAIL_TOTAL=$((FAIL_TOTAL + ${#FAILED[@]}))
    fi
    [ $ok -gt 0 ] && say "$C_YELLOW" 'Nhớ Eject (tháo an toàn) Kindle trước khi rút cáp; sách sẽ hiện trong thư viện sau vài phút.'
    [ $to_ko -gt 0 ] && say "$C_YELLOW" "$to_ko cuốn nằm bên KOReader: mở KOReader, vào thư mục $(basename "$KO_DIR")."
    rm -rf "$WORK"; WORK=''
    return 0
}

main() {
    local given line
    [ $# -eq 0 ] && [ -t 0 ] && PAUSE=1
    while [ $# -gt 0 ]; do
        case "$1" in
            --kindle|--calibre|--formats|--exclude|--profile)
                [ $# -ge 2 ] || die "Thiếu giá trị cho $1"
                case "$1" in
                    --kindle) KINDLE="$2" ;;
                    --calibre) CALIBRE="$2" ;;
                    --formats) FORMATS="$2" ;;
                    --exclude) EXCLUDES+=("$2") ;;
                    --profile) PROFILE="$2" ;;
                esac
                shift ;;
            --no-split) NO_SPLIT=1 ;;
            --include-short) INCLUDE_SHORT=1 ;;
            --old-pdf) OLD_PDF=1 ;;
            --force) FORCE=1 ;;
            --remove-original) REMOVE_ORIGINAL=1 ;;
            --dry-run) DRY_RUN=1 ;;
            --pause) PAUSE=1 ;;
            --version) echo "Kéo Thả Ebook v$VERSION"; exit 0 ;;
            -h|--help) usage; exit 0 ;;
            --) shift; while [ $# -gt 0 ]; do SOURCES+=("$1"); shift; done; break ;;
            -*) die "Không có tuỳ chọn $1 (xem --help)" ;;
            *) SOURCES+=("$1") ;;
        esac
        shift
    done

    say "$C_CYAN" "Kéo Thả Ebook v$VERSION"
    if [ -n "$CALIBRE" ]; then
        given="$CALIBRE"
        CALIBRE=$(resolve_calibre "$given") || say "$C_YELLOW" "Không thấy Calibre tại '$given', tool sẽ tự tìm."
    fi
    [ -n "$CALIBRE" ] || CALIBRE=$(find_calibre) || CALIBRE=$(request_calibre) ||
        die 'Không tìm thấy Calibre. Cài Calibre (https://calibre-ebook.com/download) rồi chạy lại tool.'
    { printf '%s\n' "$CALIBRE" >"$CALIBRE_SAVED"; } 2>/dev/null
    echo "Calibre: $CALIBRE"

    if [ -z "$KINDLE" ] && ! KINDLE=$(find_kindle); then
        [ $IS_MAC = 1 ] && line='Mở khoá màn hình Kindle và kiểm tra Finder có ổ Kindle không.' ||
            line='Mở khoá màn hình Kindle, bấm vào ổ Kindle trong trình quản lý file để gắn ổ.'
        die "Không tìm thấy Kindle. $line Sau đó chạy lại (hoặc truyền --kindle THƯ_MỤC)."
    fi
    DOCS="${KINDLE%/}/documents"
    [ -d "$DOCS" ] || die "Không có thư mục '$DOCS'."
    echo "Kindle:  $KINDLE"
    [ $NO_SPLIT = 1 ] || KO_DIR=$(find_koreader "$KINDLE") || KO_DIR=''
    CALIBRE_DEBUG="$(dirname "$CALIBRE")/calibre-debug"
    if [ ! -f "$HELPER" ] || [ ! -x "$CALIBRE_DEBUG" ]; then
        say "$C_YELLOW" 'Thiếu file KeoThaEbook-sach.py cạnh tool (hoặc calibre-debug): vẫn chuyển được, nhưng PDF dàn trang kém hơn và không tự chia sách.'
        CALIBRE_DEBUG=''; KO_DIR=''
    fi
    [ -n "$KO_DIR" ] && echo "KOReader: $KO_DIR"
    [ -n "$KO_DIR" ] && [ -d "$KO_DIR" ] && find "$KO_DIR" -type f -name '*.stktmp' -exec rm -f {} + 2>/dev/null
    find "$DOCS" -type f -name '*.stktmp' -exec rm -f {} + 2>/dev/null   # file dở của lần bị tắt ngang

    run_batch ${SOURCES[@]+"${SOURCES[@]}"}
    while [ "$PAUSE" = 1 ]; do
        printf '\n'
        say "$C_DIM" '------------------------------------------------------------'
        say "$C_YELLOW" 'Muốn chép sách: KÉO THẢ file hoặc thư mục vào cửa sổ này, rồi bấm Enter.'
        # read -e: không bị giới hạn 1024 ký tự mỗi dòng của macOS khi kéo nhiều file
        IFS= read -e -r -p 'Hoặc bấm Enter luôn để thoát: ' line || break
        split_paths "$line"
        [ ${#PATHS[@]} -gt 0 ] || break
        printf '\n'
        run_batch "${PATHS[@]}"
    done
    if [ $OK_TOTAL -gt 0 ]; then
        printf '\nThấy tool hữu ích? Giới thiệu cho người đang cần nhé. Cảm ơn bạn!\n'
    fi
    [ $FAIL_TOTAL -eq 0 ]
}

# Test nạp file này bằng "source" để thử riêng từng hàm
if [ "${BASH_SOURCE[0]}" = "$0" ]; then main "$@"; exit $?; fi
