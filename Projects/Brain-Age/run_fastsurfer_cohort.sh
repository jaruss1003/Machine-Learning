#!/bin/bash
set -u

PROJECT="$HOME/GitHub/Machine-Learning/Projects/Brain-Age"
OUT="$PROJECT/data/fastsurfer-ixi563"
SUBJECTS="$PROJECT/subjects.csv"
LOG="$OUT/cohort-run-log.csv"
DRY_RUN="${DRY_RUN:-0}"
LIMIT="${LIMIT:-0}"

mkdir -p "$OUT"
[ -f "$LOG" ] || echo "subject,status,elapsed_s,finished_at" > "$LOG"
echo "Subjects file: $SUBJECTS"
echo "Output: $OUT"
echo "Dry run: $DRY_RUN  Limit: $LIMIT"

COUNT=0
DONE=0
SKIPPED=0
FAILED=0

while IFS=, read -r SID AGE FILE; do
  [ "$SID" = "subject" ] && continue
  [ -z "$AGE" ] && continue
  COUNT=$((COUNT+1))

  if [ -s "$OUT/$SID/stats/aseg+DKT.VINN.withCC.stats" ] && \
     [ -s "$OUT/$SID/stats/cerebellum.CerebNet.stats" ]; then
    SKIPPED=$((SKIPPED+1))
    continue
  fi

  if [ "$DRY_RUN" = "1" ]; then
    echo "WOULD RUN $SID age=$AGE file=$FILE"
    [ "$COUNT" -ge 5 ] && break
    continue
  fi

  FREE_KB="$(df -k "$HOME" | awk 'NR==2 {print $4}')"
  if [ "$FREE_KB" -lt 3145728 ]; then
    echo "STOP: less than 3 GB free"
    break
  fi

  echo "===== $SID age=$AGE $(date '+%F %T') ====="
  START=$SECONDS
  caffeinate -dimsu run_fastsurfer.sh \
    --t1 "$PROJECT/data/IXI-T1/$FILE" \
    --sid "$SID" \
    --sd "$OUT" \
    --seg_only \
    --vox_size 1.0 \
    --no_hypothal
  STATUS=$?
  ELAPSED=$((SECONDS-START))
  echo "$SID,$STATUS,$ELAPSED,$(date '+%F %T')" >> "$LOG"
  echo "===== END $SID status=$STATUS elapsed=${ELAPSED}s ====="

  if [ "$STATUS" -eq 0 ] && \
     [ -s "$OUT/$SID/stats/aseg+DKT.VINN.withCC.stats" ] && \
     [ -s "$OUT/$SID/stats/cerebellum.CerebNet.stats" ]; then
    rm -f \
      "$OUT/$SID/mri/rawavg.mgz" \
      "$OUT/$SID/mri/orig/001.nii.gz" \
      "$OUT/$SID/mri/orig.mgz" \
      "$OUT/$SID/mri/orig_nu.mgz" \
      "$OUT/$SID/mri/aparc.DKTatlas+aseg.deep.mgz" \
      "$OUT/$SID/mri/aseg.auto_noCCseg.mgz"
    DONE=$((DONE+1))
  else
    FAILED=$((FAILED+1))
  fi

  if [ "$LIMIT" -gt 0 ] && [ $((DONE+FAILED)) -ge "$LIMIT" ]; then
    break
  fi
done < "$SUBJECTS"

echo "SUMMARY seen=$COUNT done=$DONE skipped=$SKIPPED failed=$FAILED"
find "$OUT" -path '*/stats/aseg+DKT.VINN.withCC.stats' | wc -l
du -sh "$OUT"
