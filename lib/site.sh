#!/usr/bin/env bash
# Site settings for the tk tools. Order: environment > etc/site.conf > defaults here.
# TK_ROOT must be set by the caller.

export USER="${USER:-$(id -un)}"
[ -f "$TK_ROOT/etc/site.conf" ] && source "$TK_ROOT/etc/site.conf"

: "${TK_DATA_ROOT:=$HOME/tk-data}"           # parallel filesystem: data, outputs, logs
: "${TK_SCRATCH:=$TK_DATA_ROOT/scratch}"
: "${TK_SLURM_ACCOUNT:=}"                    # empty = leave the line out
: "${TK_SLURM_QOS:=}"
: "${TK_SLURM_PARTITIONS:=}"                 # space separated; the first is the default
: "${TK_CONTAINER_MODULE:=singularity}"
: "${TK_CONTAINER_DIR:=$TK_DATA_ROOT/containers/sandboxes}"

TK_DEFAULT_PARTITION="${TK_SLURM_PARTITIONS%% *}"

# Nodes marked container_safe=no in etc/nodes.conf, comma separated (may be empty).
tk_unsafe_nodes() {
  [ -f "$TK_ROOT/etc/nodes.conf" ] || return 0
  awk -F'\t' '$1 !~ /^#/ && $2 == "no" { print $1 }' "$TK_ROOT/etc/nodes.conf" | paste -sd, -
}
