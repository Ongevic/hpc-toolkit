# tk shell completion -- source from ~/.bashrc:
#   source $TK_ROOT/etc/tk-completion.bash
# Completes command names from the generated index, and file paths for the
# commands that take them, so you tab through instead of typing paths.

_tk_jobids() { squeue -h -u "$USER" -o '%i' 2>/dev/null; }

_tk_complete() {
  local cur prev root index cmds
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD-1]}"
  root="${TK_ROOT:-$(dirname "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")")}"
  index="$root/etc/commands.tsv"

  if [ "$COMP_CWORD" -eq 1 ]; then
    cmds="help ls index"
    [ -f "$index" ] && cmds="$cmds $(cut -f2 "$index" | tr '\n' ' ')"
    COMPREPLY=( $(compgen -W "$cmds" -- "$cur") )
    return
  fi

  case "${COMP_WORDS[1]}" in
    why|log|eff)
      case "$cur" in
        -*) [ "${COMP_WORDS[1]}" = log ] && COMPREPLY=( $(compgen -W "-f --follow -e --err -n --lines" -- "$cur") ) ;;
        *)  COMPREPLY=( $(compgen -W "$(_tk_jobids)" -- "$cur") ) ;;
      esac ;;
    kill)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=( $(compgen -W "jobs job procs proc" -- "$cur") )
      elif [ "${COMP_WORDS[2]}" = job ]; then
        COMPREPLY=( $(compgen -W "$(_tk_jobids)" -- "$cur") )
      elif [ "${COMP_WORDS[2]}" = proc ]; then
        COMPREPLY=( $(compgen -W "$(ps -u "$USER" -o pid= 2>/dev/null)" -- "$cur") )
      fi ;;
    nodes)
      COMPREPLY=( $(compgen -W "--free --best --safe --exclude" -- "$cur") ) ;;
    queue)
      COMPREPLY=( $(compgen -W "--watch -t" -- "$cur") ) ;;
    recent)
      COMPREPLY=( $(compgen -W "--failed 12 24 48 168" -- "$cur") ) ;;
    clean)
      COMPREPLY=( $(compgen -W "--yes --days --all --caches" -- "$cur") ) ;;
    job)
      COMPREPLY=( $(compgen -W "-o --output --defaults" -- "$cur") ) ;;
    submit)
      COMPREPLY=( $(compgen -W "--dry-run" -- "$cur") $(compgen -f -X '!*.@(sbatch|sh|slurm)' -- "$cur") $(compgen -d -- "$cur") ) ;;
    peek)
      COMPREPLY=( $(compgen -f -X '!*.@(nc|nc4|csv|tsv|tif|tiff|txt)' -- "$cur")
                  $(compgen -d -- "$cur") ) ;;
    climate)
      if [ "$COMP_CWORD" -eq 2 ]; then
        COMPREPLY=( $(compgen -W "recipes merge daily shift attr" -- "$cur") )
      else
        COMPREPLY=( $(compgen -f -- "$cur") )
      fi ;;
    secrets)
      [ "$COMP_CWORD" -eq 2 ] \
        && COMPREPLY=( $(compgen -W "setup install scan history" -- "$cur") ) \
        || COMPREPLY=( $(compgen -d -- "$cur") ) ;;
    new)
      case "$prev" in
        --env)    COMPREPLY=( $(compgen -W "conda venv none" -- "$cur") ) ;;
        --domain) COMPREPLY=( $(compgen -W "$(ls "${TK_DATA_ROOT:-$HOME/tk-data}/data/raw/domains" 2>/dev/null)" -- "$cur") ) ;;
        *)        COMPREPLY=( $(compgen -W "--domain --env --packages --no-git --dry-run" -- "$cur") ) ;;
      esac ;;
    push)
      COMPREPLY=( $(compgen -W "-m --message -b --branch -r --remote --all --dry-run" -- "$cur") ) ;;
    index)
      COMPREPLY=( $(compgen -W "--rebuild --show" -- "$cur") ) ;;
    *)
      COMPREPLY=( $(compgen -f -- "$cur") ) ;;
  esac
}
complete -F _tk_complete tk
