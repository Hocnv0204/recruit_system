#!/bin/bash
# Khoi dong 3 module AI trong image Custom Template.
# Khoa bi mat truyen qua ENV luc thue may, KHONG ghi cung trong script:
# HF_READ_TOKEN, CVMATCH_HMAC_KEY, CVMATCH_DB_PASSWORD, SERVICE_TOKEN (bat buoc)
# SSH_PASSWORD, WEBHOOK_TOKEN (tuy chon)
export HF_READ_TOKEN="${HF_READ_TOKEN:-<tu tao moi tren Hugging Face>}"
export CVMATCH_HMAC_KEY="${CVMATCH_HMAC_KEY:-9287b2e20677d912e5806188233dc65ca43c562acbf064d6307766a527b50e75}"
export CVMATCH_DB_PASSWORD="${CVMATCH_DB_PASSWORD:-51q9bahPtJMJ7omoanqzpijZzYQUXrxj}"
export SERVICE_TOKEN="${SERVICE_TOKEN:-dCIDB61xHeKb7KeAFQ5QpjQlojsBT8-wuMGSx8kXzZA}"
export SSH_PASSWORD="${SSH_PASSWORD:-11022004H@h}"
set -u
mkdir -p /root/logs

missing=""
for v in HF_READ_TOKEN CVMATCH_HMAC_KEY CVMATCH_DB_PASSWORD SERVICE_TOKEN; do
  if [ -z "${!v:-}" ]; then missing="$missing $v"; fi
done
if [ -n "$missing" ]; then
  echo "LOI: thieu bien moi truong bat buoc:$missing" >&2
  echo "Hay dien cac bien nay trong muc ENV khi thue may roi khoi dong lai." >&2
  exit 1
fi
export HF_TOKEN="$HF_READ_TOKEN"

# May chu SSH de vao may kiem tra log/sua loi. Mat khau root lay tu SSH_PASSWORD.
if [ -n "${SSH_PASSWORD:-}" ]; then
  echo "root:${SSH_PASSWORD}" | chpasswd
  mkdir -p /var/run/sshd
  ssh-keygen -A >/dev/null 2>&1
  /usr/sbin/sshd
  echo "SSH da khoi dong o cong 22"
else
  echo "CANH BAO: chua dat SSH_PASSWORD, bo qua khoi dong SSH" >&2
fi

# Database M2 chay tren VPS backend 16.179.253.32:5433, may AI khong dung Postgres tai cho
# M3 cham phong van :8000
(cd /root/recruit_system/ai-service/interview/service && \
  PATH=/root/venvs/m3/bin:$PATH HIRELENS_MODE=bertscore HIRELENS_DEVICE=cuda \
  HIRELENS_THREADS=4 HIRELENS_BATCH_SIZE=8 HIRELENS_BERT_MODEL=bert-base-multilingual-cased \
  HIRELENS_USE_BUNDLED_CALIBRATION=true HIRELENS_OUTPUT=$PWD/output/module3-v2 \
  nohup /root/venvs/m3/bin/python -m src.bootstrap > /root/logs/m3.log 2>&1 &)

# M1 trich xuat CV :8001
(cd /root/recruit_system/ai-service/extraction && mkdir -p merged_model && \
  GGUF_MODEL_PATH=$PWD/merged_model/model-v9-q4_k_m.gguf \
  HF_MODEL_REPO=hocnguyen1102/hirelens-cv-extraction MODEL_AUTO_DOWNLOAD=true \
  N_GPU_LAYERS=99 KG_ENABLED=true \
  nohup /root/venvs/m1/bin/uvicorn main:app --host 0.0.0.0 --port 8001 > /root/logs/m1.log 2>&1 &)

# M2 matching :8003
(cd /root/recruit_system/ai-service/matching/service && \
  CVMATCH_ENV=prod CVMATCH_DEVICE=cuda CVMATCH_HOST=0.0.0.0 CVMATCH_PORT=8003 \
  CVMATCH_DB_URL="postgresql://cvmatch:${CVMATCH_DB_PASSWORD}@16.179.253.32:5433/cvmatch" \
  CVMATCH_HMAC_KEY="$CVMATCH_HMAC_KEY" \
  CVMATCH_SERVICE_TOKEN="$SERVICE_TOKEN" \
  CVMATCH_KB_DIR=/root/recruit_system/ai-service/matching/kb-builder/out/snapshot \
  HF_HOME=/root/.cache/huggingface \
  nohup /root/venvs/m2/bin/cvmatch api prod > /root/logs/m2.log 2>&1 &)

echo "Da khoi dong 3 module, log tai /root/logs/"
tail -f /root/logs/m1.log /root/logs/m2.log /root/logs/m3.log
