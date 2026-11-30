#!/usr/bin/env bash
# Shorts pipeline setup: Python packages + Kokoro voice model + voices (~90 MB) into ~/.cache/shorts.
# Needs network hosts huggingface.co and us.aws.cdn.hf.co (cloud session: added to the Default environment).
set -e
pip install -q kokoro-onnx soundfile scipy faster-whisper pillow numpy
C=~/.cache/shorts; mkdir -p $C
B=https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/main
[ -f $C/model_q8f16.onnx ] || curl -sSfL -o $C/model_q8f16.onnx $B/onnx/model_q8f16.onnx
for v in bm_george am_michael am_onyx am_fenrir; do [ -f $C/$v.bin ] || curl -sSfL -o $C/$v.bin $B/voices/$v.bin; done
python3 -c "
import numpy as np,glob,os
np.savez(os.path.expanduser('~/.cache/shorts/voices.npz'),**{os.path.basename(f)[:-4]:np.fromfile(f,dtype=np.float32).reshape(-1,1,256) for f in glob.glob(os.path.expanduser('~/.cache/shorts/*.bin'))})"
# speech model for word timing (downloads on first use; xet off = plain HTTPS through the proxy)
HF_HUB_DISABLE_XET=1 python3 -c "from faster_whisper import WhisperModel; WhisperModel('small.en', device='cpu', compute_type='int8')"
echo "[shorts] ready: python3 tools/shorts/make_short.py tools/shorts/stories/higher_call.json"
