#!/usr/bin/env bash
# examples/disks.yml を重ねて起動した compose に対して、録画用のディスクが見つかることを確かめる。
# 引数は CARINA_DISKS_DIR のディレクトリで、hdd1 はマウント済み、hdd2 は空のディレクトリのまま渡す。
# 起動したあとに hdd2 をマウントし、2 台とも API の一覧に出て、hdd2 を「録画に使う」にすると app からも見えることを見る
set -euo pipefail

cd "$(dirname "$0")/.."

disks=$1
base=http://127.0.0.1:$(docker compose port proxy 80 | sed 's/.*://')
jar=$(mktemp)
trap 'rm -f "$jar"' EXIT

account=$(docker compose logs --no-log-prefix app | sed -n 's/.*Sign in as \([^ ]*\) with \([^ ]*\) and change it.*/{"username":"\1","password":"\2"}/p' | tail -n 1)
if [ -z "$account" ]; then
    echo 'app のログに最初のアカウントが無い' >&2
    exit 1
fi

call() {
    curl -sS --fail-with-body -b "$jar" -c "$jar" -H "Origin: $base" -H 'Content-Type: application/json' "$@"
}
call -o /dev/null -d "$account" "$base/api/auth/login"

sudo mount -t tmpfs -o size=1g hdd2 "$disks/hdd2"

state_of() {
    call "$base/api/storage/disks" | python3 -c '
import json, sys
folder = sys.argv[1]
for disk in json.load(sys.stdin)["data"]["disks"]:
    if disk["folder"] == folder:
        print(disk["state"], disk["reason"] or "-")
' "$1"
}

wait_for() {
    local folder=$1 wanted=$2 found=''
    for _ in $(seq 1 30); do
        found=$(state_of "$folder")
        [ "$found" = "$wanted" ] && return 0
        sleep 1
    done
    echo "${folder} は「${wanted}」のはずが「${found:-一覧に無い}」" >&2
    call "$base/api/storage/disks" >&2
    return 1
}

wait_for hdd1 'notInUse -'
wait_for hdd2 'notInUse -'
call -o /dev/null -d '{"folder":"hdd2"}' "$base/api/storage/disks"
wait_for hdd2 'inUse -'
echo '起動の前と後にマウントしたディスクがどちらも見つかり、後の 1 台を録画に使える'
