#!/bin/bash
# Per-project workspaces for sway.
#
# The active project's workspaces keep their plain names (7, 9), so the normal
# $mod+7 / $mod+9 bindings always reach them. Other projects' workspaces are
# parked as "<project>:7", "<project>:9". All other workspaces are shared.
#
# Usage: project.sh pick | last | switch NAME | status

# Workspaces that belong to a project:
SLOTS=(7 9)
DEFAULT_PROJECT=main

# Keyed on the sway socket, so state resets along with the sway session.
# Line 1: current project. Line 2: previous project.
state="${SWAYSOCK:?not running under sway}.project"

current=$DEFAULT_PROJECT
previous=
load_state() {
    [ -f "$state" ] && { read -r current; read -r previous; } <"$state"
}

# Names go into sway commands and workspace names, so keep them simple. A
# leading digit would make sway treat the parked workspace as a numbered one.
clean_name() {
    local name
    name=$(printf '%s' "$1" | tr -s '[:space:]' '-' | tr -cd '[:alnum:]_.-')
    [[ $name == [0-9-]* ]] && name="_$name"
    printf '%s' "$name"
}

switch_to() {
    local target slot name output focused workspaces cmd=""
    target=$(clean_name "$1")
    [ -z "$target" ] && return 1

    # Serialise switches, in case the key is held down
    exec 9>"$state.lock"
    flock 9
    load_state
    [ "$target" = "$current" ] && return 0

    workspaces=$(swaymsg -t get_workspaces -r) || return 1
    has_workspace() { jq -e --arg n "$1" 'any(.[]; .name == $n)' <<<"$workspaces" >/dev/null; }
    focused=$(jq -r '.[] | select(.focused) | .name' <<<"$workspaces")

    for slot in "${SLOTS[@]}"; do
        has_workspace "$slot" && cmd+="rename workspace \"$slot\" to \"$current:$slot\"; "
        has_workspace "$target:$slot" && cmd+="rename workspace \"$target:$slot\" to \"$slot\"; "
    done

    # Wherever a slot was on screen, show the new project's version of it
    for slot in "${SLOTS[@]}"; do
        output=$(jq -r --arg n "$slot" '.[] | select(.visible and .name == $n) | .output' <<<"$workspaces")
        [ -n "$output" ] && cmd+="focus output \"$output\"; workspace \"$slot\"; "
        # A parked workspace can be focused directly, e.g. by clicking it in waybar
        [ "$focused" = "$target:$slot" ] && focused=$slot
    done
    cmd+="workspace \"$focused\""

    swaymsg -q -- "$cmd" || return 1
    printf '%s\n%s\n' "$target" "$current" >"$state"
    pkill -RTMIN+9 -x waybar
    return 0
}

# Previous project first, so $mod+o then Enter also jumps back
list_projects() {
    {
        [ -n "$previous" ] && echo "$previous"
        swaymsg -t get_workspaces -r |
            jq -r '.[].name | capture("^(?<p>[^:]+):(?<s>[0-9]+)$") | select(.s | IN($ARGS.positional[])) | .p' --args "${SLOTS[@]}"
        echo "$current"
    } | awk '!seen[$0]++'
}

load_state
case "$1" in
    pick)
        choice=$(list_projects | wofi --show dmenu --prompt "Project (current: $current)" --cache-file /dev/null)
        [ -n "$choice" ] && switch_to "$choice"
        ;;
    last) [ -n "$previous" ] && switch_to "$previous" ;;
    switch) switch_to "$2" ;;
    status) echo "$current" ;;
    *)
        echo "Usage: $0 pick | last | switch NAME | status" >&2
        exit 2
        ;;
esac
