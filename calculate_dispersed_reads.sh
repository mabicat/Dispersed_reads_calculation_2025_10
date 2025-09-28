# How to use
# bash calculate_dispersed_reads.sh path/to/alignment_sorted.bam path/to/output_dir

#!/bin/bash
# calculate_dispersed_reads.sh
# --------------------------------------------
# Extract dispersed reads (≥1kb apart) from a BAM alignment.
# Requires: samtools, awk
# --------------------------------------------

# --------------------------
# User Inputs (edit paths)
# --------------------------
BAM="$1"                     # Input: sorted & indexed BAM file
OUTDIR="$2"                  # Output directory
MIN_DIST=1000                # Minimum distance between reads to be considered dispersed

# --------------------------
# Check inputs
# --------------------------
if [[ -z "$BAM" || -z "$OUTDIR" ]]; then
    echo "Usage: $0 <alignment_sorted.bam> <output_directory>"
    exit 1
fi

if [[ ! -f "$BAM" ]]; then
    echo "Error: BAM file not found: $BAM"
    exit 1
fi

if [[ ! -f "${BAM}.bai" ]]; then
    echo "Error: BAM index not found. Index with: samtools index $BAM"
    exit 1
fi

mkdir -p "$OUTDIR"

# Extract base name for outputs
BASENAME=$(basename "$BAM" "_sorted.bam")

# --------------------------
# Step 1: Get mapping positions and read IDs
# --------------------------
POS_FILE="$OUTDIR/${BASENAME}_positions_ids.txt"
samtools view -F 4 "$BAM" | awk '{print $4"\t"$1}' | sort -n > "$POS_FILE"
echo "Saved positions and read IDs to: $POS_FILE"

# --------------------------
# Step 2: Identify dispersed read IDs (≥MIN_DIST apart)
# --------------------------
DISPERSED_IDS="$OUTDIR/${BASENAME}_dispersed_readIDs.txt"
awk -v min_dist="$MIN_DIST" '
NR==1 {prev_pos=$1; prev_id=$2; print prev_id; next}
{if ($1 - prev_pos >= min_dist) {print $2}; prev_pos=$1; prev_id=$2}
' "$POS_FILE" > "$DISPERSED_IDS"

NUM_DISPERSED=$(wc -l < "$DISPERSED_IDS")
echo "Dispersed reads (≥${MIN_DIST}bp apart): $NUM_DISPERSED"
echo "Read IDs saved to: $DISPERSED_IDS"

# --------------------------
# Step 3: Extract dispersed reads as FASTA
# --------------------------
DISPERSED_FASTA="$OUTDIR/${BASENAME}_dispersed_reads.fasta"
samtools fasta -F 4 "$BAM" | awk '
BEGIN {
    while(getline<"'"$DISPERSED_IDS"'") {ids[$1]=1}
}
/^>/ {
    header=$0; sub(/^>/,"",header); getline seq; if(header in ids) {print ">"header"\n"seq}
}
' > "$DISPERSED_FASTA"

echo "Dispersed reads FASTA saved to: $DISPERSED_FASTA"

# --------------------------
# Done
# --------------------------
echo "Dispersed reads extraction complete."
