#!/bin/bash
# Per-project workspaces for sway.
#
# The active project's workspaces (see SLOTS) keep their plain names, e.g. "9",
# so the normal $mod+9 binding always reaches them. Other projects' workspaces
# are parked as e.g. "<project>:9". Workspaces not in SLOTS are shared.
#
# Usage: project.sh pick            choose a project to switch to
#        project.sh last            switch to the previous project
#        project.sh switch NAME
#        project.sh rename [NAME]   rename the current project
#        project.sh move [NAME]     send the focused window to another project
#        project.sh status          print the current project

# Workspaces that belong to a project:
SLOTS=(2 5 6 7 9)
DEFAULT_PROJECT=main

# Keyed on the sway socket, so state resets along with the sway session.
# Line 1: current project. Line 2: previous project.
state="${SWAYSOCK:?not running under sway}.project"

current=$DEFAULT_PROJECT
previous=
load_state() {
    [ -f "$state" ] && { read -r current; read -r previous; } <"$state"
}

save_state() {
    printf '%s\n%s\n' "$current" "$previous" >"$state"
    pkill -RTMIN+9 -x waybar
    return 0
}

# Serialise changes, in case a key is held down
lock_state() {
    exec 9>"$state.lock"
    flock 9
    load_state
}

fail() {
    echo "$1" >&2
    notify-send "Projects" "$1"
    return 1
}

menu() {
    local prompt=$1
    shift
    # wofi filters every 100ms by default, so typing a name and quickly hitting
    # Enter would choose the stale selection
    wofi --show dmenu --prompt "$prompt" --cache-file /dev/null --define filter_rate=10 "$@"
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

    lock_state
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
    previous=$current
    current=$target
    save_state
}

# The current project's workspaces have plain names, so only the state changes
rename_current() {
    local name
    name=$(clean_name "$1")
    [ -z "$name" ] && return 1

    lock_state
    [ "$name" = "$current" ] && return 0
    if list_projects | grep -Fxq -- "$name"; then
        fail "Project \"$name\" already exists"
        return 1
    fi
    current=$name
    save_state
}

# Send the focused window to the same slot in another project, without following
# it. From a shared workspace there is no matching slot, so ask for one.
move_window() {
    local target=$1 window workspace source="" slot="" s
    # Note the window now, as focus may change while a menu is open
    window=$(swaymsg -t get_tree -r |
        jq -r 'first(.. | objects | select(.focused? == true and (.type == "con" or .type == "floating_con"))) | .id')
    if [ -z "$window" ]; then
        fail "No window focused"
        return 1
    fi

    workspace=$(swaymsg -t get_workspaces -r | jq -r '.[] | select(.focused) | .name')
    for s in "${SLOTS[@]}"; do
        case "$workspace" in
            "$s") slot=$s source=$current ;;
            *:"$s") slot=$s source=${workspace%:*} ;;
        esac
    done

    [ -z "$target" ] && target=$(list_projects | grep -Fxv -- "$source" | menu "Move window to project")
    target=$(clean_name "$target")
    [ -z "$target" ] && return 1
    [ -z "$slot" ] && slot=$(printf '%s\n' "${SLOTS[@]}" | menu "Workspace in $target")
    [[ " ${SLOTS[*]} " == *" $slot "* ]] || return 1

    lock_state
    [ "$target" = "$current" ] && workspace=$slot || workspace=$target:$slot
    swaymsg -q -- "[con_id=$window] move container to workspace \"$workspace\""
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
        choice=$(list_projects | menu "Project (current: $current)")
        [ -n "$choice" ] && switch_to "$choice"
        ;;
    last) [ -n "$previous" ] && switch_to "$previous" ;;
    switch) switch_to "$2" ;;
    rename)
        # --exec-search: take the typed text as is
        name=${2:-$(menu "Rename $current to" --exec-search </dev/null)}
        [ -n "$name" ] && rename_current "$name"
        ;;
    move) move_window "$2" ;;
    status) echo "$current" ;;
    *)
        echo "Usage: $0 pick | last | switch NAME | rename [NAME] | move [NAME] | status" >&2
        exit 2
        ;;
esac
