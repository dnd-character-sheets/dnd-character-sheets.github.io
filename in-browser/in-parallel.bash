# in-parallel.bash -- for bash scripts to source

# in_parallel JOBS COMMAND ITEM...: the output of `COMMAND ITEM` for each
# ITEM, in order, with up to JOBS commands running at once; fails if any fails
in_parallel() (
  max=$1 command=$2
  shift 2
  out=$(mktemp -d)
  trap 'rm -rf "$out"' EXIT
  for ((i = 1; i <= $#; i++)); do
    (( $(jobs -rp | wc -l) < max )) || wait -n || :
    "$command" "${!i}" > "$out/$i" &
    pids[i]=$!
  done
  status=0
  for ((i = 1; i <= $#; i++)); do
    wait "${pids[i]}" || status=1
    cat "$out/$i"
  done
  exit $status
)
