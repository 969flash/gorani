#!/bin/zsh
# 고급 모델 칸 영상 — 세로 Rhino 캡처(1080×1920, gorani-sns tools/build_reel_detail.py master의 글자 없는 3D 영상)를
# 가로 1080×828(2D 자료 칸 영상과 같은 비율)로 잘라 웹용 assets/detail-3d-advanced.mp4·.webm·-poster.jpg로 만든다
#
# 자르기  인트로는 모델이 아래쪽에 있어 띠를 내리고(y=708), 옥상 난간으로 확대해 들어가는 90~113프레임 동안 가운데(546)로 옮긴다
# 반복    끝(전체 모델)과 처음(인트로)은 카메라 각도가 달라 그냥 겹치면 두 겹으로 보인다.
#         끝을 0.3초 멈춘 뒤 흰빛을 88%까지 띄우며 처음 18프레임으로 녹이고(마지막 프레임은 17프레임 그대로), 출력은 18프레임부터 시작해 이음매 없이 돈다
#
# zsh tools/detail_advanced.sh [원본=~/Gorani/promo_rec/detail_3d.mp4] [H.264 CRF=28] [VP9 CRF=48]
# 필요: ffmpeg(libx264, libvpx-vp9). 끝나면 다섯 언어 페이지 video의 width·height가 1080·828인지 확인
set -euo pipefail
src=${1:-~/Gorani/promo_rec/detail_3d.mp4}; Q=${2:-28}; QV=${3:-48}
root=${0:A:h:h}; tmp=$(mktemp -d); trap 'rm -rf $tmp' EXIT
N=$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$src")
X=18; HOLD=9; FPS=30
crop="crop=1080:828:0:'st(0,clip((n-90)/23,0,1));708-162*ld(0)*ld(0)'"
# xfade 사용자 식은 여러 스레드가 함께 계산하므로 st/ld 변수를 쓰지 않는다(쓰면 잡음이 섞인다)
fade="(A*P+B*(1-P))*(1-0.88*sin(PI*P))+255*0.88*sin(PI*P)"
off=$(( (N - X + HOLD - X) / (FPS * 1.0) ))
ffmpeg -nostdin -v error -y -i "$src" -an -filter_complex \
  "[0:v]${crop},format=gbrp,split[a][b];[a]trim=start_frame=${X},setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop=${HOLD}[main];[b]trim=end_frame=${X},setpts=PTS-STARTPTS[head];[main][head]xfade=transition=custom:expr='${fade}':duration=$(( (X - 1) / (FPS * 1.0) )):offset=${off},format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -crf 10 -preset fast $tmp/master.mp4

# 웹용: 소리 없음, 처음부터 바로 재생(faststart). WebM(VP9)은 같은 화질에 약 3/4 크기라 지원 브라우저가 먼저 고른다
ffmpeg -nostdin -v error -y -i $tmp/master.mp4 -an -pix_fmt yuv420p -c:v libx264 -profile:v high -preset veryslow -crf $Q -g 90 -movflags +faststart $root/assets/detail-3d-advanced.mp4
for pass in 1 2; do
  out=/dev/null; fmt=(-f null); (( pass == 2 )) && { out=$root/assets/detail-3d-advanced.webm; fmt=(); }
  ffmpeg -nostdin -v error -y -i $tmp/master.mp4 -an -pix_fmt yuv420p -c:v libvpx-vp9 -b:v 0 -crf $QV -row-mt 1 -deadline good -cpu-used 1 -g 90 -pass $pass -passlogfile $tmp/vp9 $fmt $out
done
ffmpeg -nostdin -v error -y -i $tmp/master.mp4 -frames:v 1 -q:v 3 $root/assets/detail-3d-advanced-poster.jpg
ls -l $root/assets/detail-3d-advanced*
