#!/bin/sh
input=$(cat)

# --- ANSI color constants ---------------------------------------------------
BOLD_WHITE=$(printf '\033[1;37m')
DIM=$(printf '\033[2m')
GREEN=$(printf '\033[32m')
YELLOW=$(printf '\033[33m')
RED=$(printf '\033[31m')
CYAN=$(printf '\033[36m')
RESET=$(printf '\033[0m')

SEP="${DIM} · ${RESET}"

# --- Extract cwd from JSON -------------------------------------------------
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')

# --- Git cache: workspace-based, 5s TTL ------------------------------------
# Uses a fixed path derived from the cwd so the same file is reused on every
# keypress (a new process each time). PID-based paths must NOT be used here.
cwd_hash=$(printf '%s' "$cwd" | md5 | cut -c1-8)
git_cache_file="${TMPDIR:-/tmp}/statusline-git-${cwd_hash}"
git_cache_ttl=5

now=$(date +%s)

# Try to read git info from the workspace cache.
git_branch=""
git_dirty=""
use_git_cache=0
if [ -f "$git_cache_file" ]; then
  git_cache_mtime=$(stat -f %m "$git_cache_file" 2>/dev/null || echo 0)
  git_cache_age=$((now - git_cache_mtime))
  if [ "$git_cache_age" -lt "$git_cache_ttl" ]; then
    use_git_cache=1
  fi
fi

if [ "$use_git_cache" = "1" ]; then
  cached_git=$(cat "$git_cache_file" 2>/dev/null || echo "")
  git_branch=$(echo "$cached_git" | cut -d'|' -f1)
  git_dirty=$(echo "$cached_git" | cut -d'|' -f2)
else
  git_branch=$(git -C "$cwd" branch --show-current 2>/dev/null || true)
  if [ -n "$git_branch" ]; then
    dirty=$(git -C "$cwd" status --porcelain 2>/dev/null)
    [ -n "$dirty" ] && git_dirty="*"
  fi
  # Write cache: `branch|dirty` (dirty is "*" or empty)
  printf '%s|%s' "$git_branch" "$git_dirty" > "$git_cache_file"
fi

# Colored git segment for display.
git_segment_colored=""
if [ -n "$git_branch" ]; then
  if [ -n "$git_dirty" ]; then
    git_segment_colored="${YELLOW}${git_branch}${git_dirty}${RESET}"
  else
    git_segment_colored="${GREEN}${git_branch}${RESET}"
  fi
fi

# --- Rate limit fields (parsed once, used in both line 1 model check and line 2) ---
five_h_raw=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // ""')
week_raw=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // ""')

# --- Always-fresh fields: cwd, context %, cost, duration -------------------
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
cost_raw=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')
duration_ms=$(echo "$input" | jq -r '.cost.total_duration_ms // empty')

short_cwd=$(echo "$cwd" | awk -F'/' '{
  n=NF
  if (n >= 2) printf "%s/%s", $(n-1), $n
  else print $n
}')

# Build a colored 10-char ASCII progress bar from a 0-100 percentage.
# Color thresholds: <50% green | 50-79% yellow | >=80% red
make_bar() {
  pct=$1
  filled=$(( pct * 10 / 100 ))
  [ "$filled" -gt 10 ] && filled=10
  bar=""
  i=0
  while [ "$i" -lt "$filled" ]; do bar="${bar}#"; i=$(( i + 1 )); done
  while [ "$i" -lt 10 ];        do bar="${bar}."; i=$(( i + 1 )); done

  if [ "$pct" -ge 80 ]; then
    bar_color="$RED"
  elif [ "$pct" -ge 50 ]; then
    bar_color="$YELLOW"
  else
    bar_color="$GREEN"
  fi

  printf "%s[%s]%s" "$bar_color" "$bar" "$RESET"
}

# Returns the ANSI color code matching the usage percentage.
pct_color() {
  pct=$1
  if [ "$pct" -ge 80 ]; then
    printf "%s" "$RED"
  elif [ "$pct" -ge 50 ]; then
    printf "%s" "$YELLOW"
  else
    printf "%s" "$GREEN"
  fi
}

# Format cost as "$0.12" (two decimal places).
format_cost() {
  raw=$1
  # Use awk for portable floating-point formatting.
  echo "$raw" | awk '{ printf "$%.2f", $1 }'
}

# Format duration_ms as "Xm Ys" or just "Ys" when under a minute.
format_duration() {
  ms=$1
  total_s=$(echo "$ms" | awk '{ printf "%d", $1 / 1000 }')
  mins=$(( total_s / 60 ))
  secs=$(( total_s % 60 ))
  if [ "$mins" -gt 0 ]; then
    printf "%dm %ds" "$mins" "$secs"
  else
    printf "%ds" "$secs"
  fi
}

# --- Assemble Line 1: dir · branch · model ---------------------------------
# Model name is parsed from JSON directly; it is fast (already in memory)
# and avoids having to probe ANSI-byte content in the slow-cache string.
model_display_raw=$(echo "$input" | jq -r '.model.display_name // ""')
model_display=$(echo "$model_display_raw" | sed 's/^Claude //')

line1="${BOLD_WHITE}${short_cwd}${RESET}"
[ -n "$git_segment_colored" ] && line1="${line1}${SEP}${git_segment_colored}"
[ -n "$model_display" ] && line1="${line1}${SEP}${CYAN}${model_display}${RESET}"

# --- Assemble Line 2: [bar] PCT% · $cost · duration · 5h:N% ---------------
line2=""

if [ -n "$used" ]; then
  used_int=$(printf '%.0f' "$used")
  bar=$(make_bar "$used_int")
  col=$(pct_color "$used_int")
  line2="${bar} ${col}${used_int}%${RESET}"
fi

if [ -n "$cost_raw" ]; then
  cost_str=$(format_cost "$cost_raw")
  cost_segment="${YELLOW}${cost_str}${RESET}"
  if [ -n "$line2" ]; then
    line2="${line2}${SEP}${cost_segment}"
  else
    line2="${cost_segment}"
  fi
fi

if [ -n "$duration_ms" ]; then
  dur_str=$(format_duration "$duration_ms")
  dur_segment="${DIM}${dur_str}${RESET}"
  if [ -n "$line2" ]; then
    line2="${line2}${SEP}${dur_segment}"
  else
    line2="${dur_segment}"
  fi
fi

# Rate limits on line 2 (dim gray, red if >=80%).
limits_line2=""
if [ -n "$five_h_raw" ]; then
  five_h_int=$(printf '%.0f' "$five_h_raw")
  if [ "$five_h_int" -ge 80 ]; then
    lim_color="$RED"
  else
    lim_color="$DIM"
  fi
  limits_line2="${lim_color}5h:${five_h_int}%${RESET}"
fi
if [ -n "$week_raw" ]; then
  week_int=$(printf '%.0f' "$week_raw")
  if [ "$week_int" -ge 80 ]; then
    lim_color="$RED"
  else
    lim_color="$DIM"
  fi
  week_str="${lim_color}7d:${week_int}%${RESET}"
  if [ -n "$limits_line2" ]; then
    limits_line2="${limits_line2} ${week_str}"
  else
    limits_line2="$week_str"
  fi
fi
if [ -n "$limits_line2" ]; then
  if [ -n "$line2" ]; then
    line2="${line2}${SEP}${limits_line2}"
  else
    line2="${limits_line2}"
  fi
fi

# --- Output ----------------------------------------------------------------
if [ -n "$line2" ]; then
  printf "%s\n%s" "$line1" "$line2"
else
  printf "%s" "$line1"
fi
