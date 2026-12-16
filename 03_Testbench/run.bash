#!/bin/bash
# ============================================================
# Project      : NVDLA APB2CSB UVM Verification
# Group        : Group 08
# File         : run.bash
# Description  : Regression run script (EDA Playground)
# Author       : Thieu Thanh TRUNG and Claude
# Owner        : Thieu Thanh TRUNG
# Created Date : 2026-11-25
# Revision     : Rev_02
# Last Modified: 2026-12-03
# Modified By  : Thieu Thanh TRUNG and Claude
# Contributors : Thieu Thanh TRUNG
# Status       : Under Review
# Revision History:
# Rev_01 | Thieu Thanh TRUNG | Initial implementation
# Rev_02 | Thieu Thanh TRUNG and Claude | Added file header
# ============================================================
# -----------------------------------------------------------------------------
# apb2csb regression with functional coverage (Xcelium, EDA Playground "Use run.bash shell script")
# Run it several times, one STAGE per run, to stay under the runtime limit:
#   STAGE=directed   compile, T01/T03/T04/T05, ALL (union), lat0       (~1 min)
#   STAGE=rand       rand_test,       seeds SEED_FROM..SEED_TO
#   STAGE=slow       slow_test,       seeds SEED_FROM..SEED_TO
#   STAGE=rand_reset rand_reset_test, seeds SEED_FROM..SEED_TO
#   STAGE=mutation   M01..M11 (testbench.sv mutation layer, +APB2CSB_MUT=n) on all_test; shows which check catches each
#   STAGE=all_big    all_big_test (T01-T06 + random resets, 10x more traffic), seeds SEED_FROM..SEED_TO
#                    (use +ALL_SCALE=<n> in run_test to change the 10x)
# Each run compiles once, runs its stage, prints the summary table.
# Edit the three lines below, then press Run.
# -----------------------------------------------------------------------------
STAGE=all_big
SEED_FROM=1
SEED_TO=10

EXTRA=""
#EXTRA="+SVA_OFF"
#EXTRA="+SCB_OFF"

SRC="design.sv testbench.sv"
UVM="-uvm -uvmhome CDNS-1.2"
GREP_KEY="SCB|Errors by check|\[COV\]|UVM_(ERROR|FATAL) :|TEST (PASSED|FAILED)|\[SVA\]"

rm -rf cov_work xcelium.d *.log out_summary.txt dump.vcd

# ---- 1. Compile + elaborate once ----
xrun -elaborate $UVM -access +rwc -coverage u -timescale 1ns/1ns -sysv \
     +incdir+. $SRC -l compile.log || { echo "COMPILE FAILED"; exit 1; }

# sim <log> <xrun args...> : run one simulation, all output goes to the log only
sim () {
  local lg=$1; shift
  xrun -R $UVM -covoverwrite "$@" -l $lg > /dev/null 2>&1
}

run_test () {   # run_test <test> <tag> [seed]
  local sd=""; [ -n "$3" ] && sd="-svseed $3"
  sim run_$2.log $sd -covtest $2 +UVM_TESTNAME=apb2csb_$1_test
  grep -E "$GREP_KEY" run_$2.log | head -40
}

case $STAGE in
directed)
  for t in basic corner reset b2b_fast; do
    echo "================ $t ================"
    run_test $t $t
  done
  echo "================ ALL (union coverage) ================"
  run_test all ALL
  echo "================ lat0 (T07, observation only) ================"
  sim run_lat0.log -covtest lat0 +UVM_TESTNAME=apb2csb_lat0_test
  grep -E "T07|TEST (PASSED|FAILED)" run_lat0.log
  ;;
rand|slow|rand_reset|all_big)
  for seed in $(seq $SEED_FROM $SEED_TO); do
    echo "================ $STAGE seed $seed ================"
    run_test $STAGE ${STAGE}_$seed $seed
    n=$(grep -n -m1 "^UVM_ERROR .*@" run_${STAGE}_$seed.log | cut -d: -f1)
    if [ -n "$n" ]; then
      echo "---- first error, $STAGE seed $seed (40 lines before) ----"
      sed -n "$((n>40?n-40:1)),$((n+3))p" run_${STAGE}_$seed.log | grep -E "SCB|APB|CSB|UVM_ERROR"
    fi
  done
  ;;
mutation)
  DESC=("" "addr = paddr[16:1]" "nposted = 1" "write inverted" "two wdat bits swapped" "addr uses paddr[18]" \
        "rd_trans_low never set" "rd_trans_low never cleared" "valid ignores penable" "write pready always 1" \
        "reset keeps rd_trans_low" "prdata one cycle late")
  echo "================ baseline (no mutation) ================"
  sim run_mut_0.log -covtest base +UVM_TESTNAME=apb2csb_all_test +APB2CSB_MUT=0 +UVM_MAX_QUIT_COUNT=10,NO $EXTRA
  grep -E "TEST (PASSED|FAILED)|UVM_(ERROR|FATAL) :" run_mut_0.log | head -5
  for m in $(seq 1 11); do
    echo "================ M$(printf %02d $m): ${DESC[$m]} ================"
    sim run_mut_$m.log -covtest mut$m +UVM_TESTNAME=apb2csb_all_test +APB2CSB_MUT=$m +UVM_MAX_QUIT_COUNT=10,NO $EXTRA
    grep -E "MUTATION|TB TIMEOUT" run_mut_$m.log | head -2
    grep -E "UVM_(ERROR|FATAL) :" run_mut_$m.log | head -2 | tr '\n' ' '; echo
  done
  ;;
*) echo "unknown STAGE=$STAGE"; exit 1 ;;
esac

# ---- IMC merge, only if IMC is installed somewhere ----
IMC=$(command -v imc || find / -maxdepth 6 -type f -name imc 2>/dev/null | head -1)
if [ -n "$IMC" ]; then
  cat > merge.tcl <<'TCL'
merge cov_work/scope/* -overwrite -out all_apb2csb
load -run cov_work/scope/all_apb2csb
report -summary -metrics covergroup
report -detail -metrics covergroup -out cov_detail.txt
exit
TCL
  echo "================ IMC MERGE ($IMC) ================"
  $IMC -exec merge.tcl -nocopyright -l imc.log
fi

# ---- Summary table ----
stat () {   # stat <glob> <xfer|reset> -> "min / avg / max"
  grep -h "\[COV\].*cg_$2=" $1 2>/dev/null | sed -E "s/.*cg_$2=([0-9.]+)%.*/\1/" | \
    awk 'BEGIN{mn=1e9;mx=-1}{v=$1+0;s+=v;n++;if(v<mn)mn=v;if(v>mx)mx=v}
         END{if(n)printf "%.1f / %.1f / %.1f",mn,s/n,mx; else printf "n/a"}'
}
TR=0; TP=0; TF=0
row () {   # row <label> <glob>
  local r=0 p=0 f=0 lf
  for lf in $2; do
    [ -f "$lf" ] || continue
    r=$((r+1))
    if grep -q "TEST PASSED" $lf && ! grep -qE "^UVM_(ERROR|FATAL) .*@|\*E," $lf; then p=$((p+1)); else f=$((f+1)); fi
  done
  [ $r -eq 0 ] && return
  printf "| %-16s | %4d | %4d | %4d | %-23s | %-23s |\n" "$1" $r $p $f "$(stat "$2" xfer)" "$(stat "$2" reset)"
  TR=$((TR+r)); TP=$((TP+p)); TF=$((TF+f))
}
if [ $STAGE = mutation ]; then
  {
    echo "STAGE=mutation (test: apb2csb_all_test)"
    grep -q "TEST PASSED" run_mut_0.log && echo "Baseline (MUT=0): PASS" || echo "Baseline (MUT=0): FAIL  <-- fix this first"
    echo "+-----+---------------------------+----------+------------------------------------------+"
    printf "| %-3s | %-25s | %-8s | %-40s |\n" Mut "Mutation" Result "Caught by (check / SVA ids)"
    echo "+-----+---------------------------+----------+------------------------------------------+"
    K=0
    for m in $(seq 1 11); do
      lf=run_mut_$m.log
      ids=$(grep -E "^UVM_(ERROR|FATAL) .*@" $lf | sed -E 's/.*\[SVA\] (A[0-9]+):.*/\1/; t; s/.*\[([A-Za-z0-9_]+)\].*/\1/' | sort -u | tr '\n' ' ')
      grep -q "TB TIMEOUT" $lf && ids="$ids TIMEOUT"
      [ -n "$EXTRA" ] && ids=$(echo $ids | sed 's/TIMEOUT//')
      
      if ! grep -q "MUTATION M$(printf %02d $m) ACTIVE" $lf; then res=INVALID
      elif [ -n "$(echo $ids)" ] || ! grep -q "TEST PASSED" $lf; then res=KILLED; K=$((K+1))
      else res=SURVIVED; fi
      printf "| M%02d | %-25s | %-8s | %-40s |\n" $m "${DESC[$m]}" $res "$(echo $ids | cut -c1-40)"
    done
    echo "+-----+---------------------------+----------+------------------------------------------+"
    echo "Mutation score: $K / 11 killed"
    echo "SURVIVED = the testbench did not notice the injected fault: add a check or a test."
    echo "INVALID  = the mutation was not active in that run (check run_mut_N.log)."
  } | tee out_summary.txt
  exit 0
fi
L="+------------------+------+------+------+-------------------------+-------------------------+"
{
  echo "STAGE=$STAGE"
  echo "$L"
  printf "| %-16s | %4s | %4s | %4s | %-23s | %-23s |\n" Test Runs Pass Fail "cg_xfer % min/avg/max" "cg_reset % min/avg/max"
  echo "$L"
  if [ $STAGE = directed ]; then
    for t in basic corner reset b2b_fast; do row "$t" "run_$t.log"; done
    echo "$L"
    printf "| %-16s | %4d | %4d | %4d | %-23s | %-23s |\n" "SUBTOTAL" $TR $TP $TF "" ""
    row "ALL (union)" "run_ALL.log"
  else
    row "$STAGE" "run_${STAGE}_[0-9]*.log"
    printf "| %-16s | %4d | %4d | %4d | %-23s | %-23s |\n" "TOTAL" $TR $TP $TF "" ""
  fi
  echo "$L"
  echo "Pass rate: $(awk -v p=$TP -v r=$TR 'BEGIN{printf "%.1f",r?100*p/r:0}')%"
  CL=run_ALL.log; [ $STAGE = all_big ] && CL=run_all_big_$SEED_TO.log
  if [ -f $CL ]; then
    echo "Per-coverpoint ($CL):"; grep -h "\[COVP\]" $CL | grep per-coverpoint | sed -E 's/.*per-coverpoint: /  /'
    echo "Missing bins ($CL):";   grep -h "\[COVM\]" $CL | grep MISSING | sed -E 's/.*MISSING bin: /  /' | grep . || echo "  none"
  fi
  if [ $STAGE != directed ]; then
    echo "Transactions per run (from SCB line, wr=/rd=):"
    for lf in run_${STAGE}_[0-9]*.log; do
      ln=$(grep -h "SCB" $lf | grep -E "wr=[0-9]+" | tail -1)
      wr=$(echo "$ln" | grep -o "wr=[0-9]*" | tail -1 | cut -d= -f2)
      rd=$(echo "$ln" | grep -o "rd=[0-9]*" | tail -1 | cut -d= -f2)
      echo "$lf ${wr:-0} ${rd:-0}"
    done | awk '{w=$2;r=$3;t=w+r; printf "  %-24s wr=%5d rd=%5d total=%5d\n",$1,w,r,t;
                 sw+=w;sr+=r;st+=t;n++; if(n==1||t<mn)mn=t; if(t>mx)mx=t}
                 END{if(n) printf "  runs=%d  total=%d (wr=%d rd=%d)  per run min/avg/max = %d / %.0f / %d\n",n,st,sw,sr,mn,st/n,mx}'
  fi
  if [ -f $CL ]; then
    echo "SVA (assertions + cover properties, $CL):"
    echo "  failures (UVM_ERROR [SVA]): $(grep -c '^UVM_ERROR .*\[SVA\]' $CL)"
    grep -h "\[SVAR\]" $CL | sed -E 's/^\[SVAR\] /  /'
    grep -h "\[SVAR\]" $CL | grep -v "failures (total)" | grep -E "= 0$" | sed -E 's/^\[SVAR\] /  WARNING never exercised: /'
  fi
  echo "Union coverage = run_ALL.log (T01-T06 + random resets in one simulation); other rows are single-run."
  [ $TF -ne 0 ] && { echo "FAILED logs:"; for lf in run_*.log; do [ "$lf" = run_lat0.log ] && continue; { grep -q "TEST PASSED" $lf && ! grep -qE "^UVM_(ERROR|FATAL) .*@|\*E," $lf; } || echo "  $lf"; done; }
} | tee out_summary.txt
