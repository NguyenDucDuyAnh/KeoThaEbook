#!/bin/bash
# macOS: bấm đúp file này để mở Kéo Thả Ebook trong Terminal.
exec /bin/bash "$(cd "$(dirname "$0")" && pwd)/KeoThaEbook.sh" --pause "$@"
