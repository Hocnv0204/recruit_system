#!/bin/bash
set -u
mkdir -p /root/logs
export HF_TOKEN="${HF_READ_TOKEN:-}"
export CVMATCH_DB_PASSWORD="${CVMATCH_DB_PASSWORD:-cvmatch-local}"
(cd /root/recruit_system/ai-service/interview/service && PATH=/root/venvs/m3/bin:$PATH HIRELENS_MODE=bertscore HIRELENS_DEVICE=cuda HIRELENS_THREADS=4 HIRELENS_BATCH_SIZE=8 HIRELENS_BERT_MODEL=bert-base-multilingual-cased HIRELENS_USE_BUNDLED_CALIBRATION=true HIRELENS_OUTPUT=$PWD/output/module3-v2 nohup /root/venvs/m3/bin/python -m src.bootstrap > /root/logs/m3.log 2>&1 &)
(cd /root/recruit_system/ai-service/extraction && mkdir -p merged_model && GGUF_MODEL_PATH=$PWD/merged_model/model-v9-q4_k_m.gguf HF_MODEL_REPO=hocnguyen1102/hirelens-cv-extraction MODEL_AUTO_DOWNLOAD=true N_GPU_LAYERS=99 KG_ENABLED=true nohup /root/venvs/m1/bin/uvicorn main:app --host 0.0.0.0 --port 8001 > /root/logs/m1.log 2>&1 &)
(cd /root/recruit_system/ai-service/matching/service && CVMATCH_ENV=prod CVMATCH_DEVICE=cuda CVMATCH_HOST=0.0.0.0 CVMATCH_PORT=8003 CVMATCH_DB_URL="postgresql://cvmatch:${CVMATCH_DB_PASSWORD}@16.179.253.32:5433/cvmatch" CVMATCH_SERVICE_TOKEN="${SERVICE_TOKEN:-}" CVMATCH_KB_DIR=/root/recruit_system/ai-service/matching/kb-builder/out/snapshot HF_HOME=/root/.cache/huggingface nohup /root/venvs/m2/bin/cvmatch api prod > /root/logs/m2.log 2>&1 &)
echo "Da khoi dong 3 module, log tai /root/logs/"
tail -f /root/logs/m1.log /root/logs/m2.log /root/logs/m3.log
