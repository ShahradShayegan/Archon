#!/bin/bash
# shellcheck disable=SC2034

# ============================
# Archon Menu
# (Arrow_key Menu for Archon.sh)
#
#
# Version: 2.4.0
# ============================



# exit from script when a pipe fail
set -o pipfail  


# ---------- Preconditions ----------


SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

ARCHON_SH="$ُSCRIPT_DIR/Archon.sh"

CONFIG_DIR="$SCRIPT_DIR/Archon_Configs"

CONFIG_FILE="$CONFIG_DIR/Archon.conf"

LOG_DIR="$SCRIPT_DIR/Archon_Logs"



# if bash is older than 4 it get error

if (( BASH_VERSINFO[0] < 4 )); then
    echo "[ERROR] Archon Menu needs Bash 4 or newer." >&2
    exit 1

fi


# its meen input & outpu should be for terminal you cant use it is pipeline and cron
if [[ ! -t 0 || ! -t 1 ]]; then
    echo "[ERROR] Archon Menu needs an intractive terminal." >&2
    exit 1
fi


# if the TERM varieble have a value it use that else it replace with dumb
# if teminal doesnt have a essenatial futures the menu will not open
if [[ "${TERM:-dumb}" == "dumb" ]]; then
    echo "[ERROR] Unsupported terminal (TERM=${TERM:-unset})." >&2
    exit 1
fi

if [[ ! -f "$ARCHON_SH" ]]; then
    echo "[ERROR] Archon.sh not found next to this script: $ARCHON_SH" >&2
    exit 1
fi


# it find a first line that (# Version: ) writed for input and then for output it will delete a (# Version: ) and it just a number 
ARCHON_VERSION="$(grep -m1 '^# Version:' "$ARCHON_SH" | sed 's/^# Version: *//')"

# if the (# Vesion: ) didnt find the out put will be (?)
ARCHON_VERSION="${ARCHON_VERSION:-?}"



# ---------- Home Diretory of the real users (also when they start with sudo) ----------


# if the user was root and use sudo then it will find the user data in passwd and it will get the home dir of that user
# else REAL_NAME is eq $HOME or /
# in the last step it check if REAL_HOME is a real dir or not if id isnt a dir RAEL_HOME will eq / 
if [[ $EUID -eq 0 && -n "${SUDO_USER:-}" ]]; then
    REAL_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)"

else 
    REAL_HOME="${HOME:-/}"
fi
[[ -d "$REAL_HOME" ]] || REAL_HOME="/"



# ---------- Colors and Box Characters ----------

ESC=$'\e'
C_RESET="${ESC}[0m"

if [[ -z "${NO_COLOR:-}" ]]; then
	C_SCREEN="${ESC}[0;97;44m"        # white on blue (screen background)
	C_BOX="${ESC}[0;30;47m"           # black on white (menu box)
	C_TITLE_DEFAULT="${ESC}[1;34;47m" # bold blue on white
	C_TITLE_ERR="${ESC}[1;31;47m"     # bold red on white
	C_TITLE_OK="${ESC}[1;32;47m"      # bold green on white
	C_SEL="${ESC}[1;97;44m"           # bold white on blue (selected row)
	C_INPUT="${ESC}[1;30;46m"         # bold black on cyan (input field)
	C_SHADOW="${ESC}[0;30;40m"        # black (drop shadow)

else
	C_SCREEN=""
	C_BOX=""
	C_TITLE_DEFAULT="${ESC}[1m"
	C_TITLE_ERR="${ESC}[1m"
	C_TITLE_OK="${ESC}[1m"
	C_SEL="${ESC}[7m"
	C_INPUT="${ESC}[4m"
	C_SHADOW=""
fi

TITLE_COLOR="$C_TITLE_DEFAULT"


# for this i use AI but it will make a border for Title.
if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" =~ [Uu][Tt][Ff]-?8 ]]; then
	B_TL='╔'; B_TR='╗'; B_BL='╚'; B_BR='╝'; B_H='═'; B_V='║'; B_ML='╠'; B_MR='╣'; MARK='▶'
else
	B_TL='+'; B_TR='+'; B_BL='+'; B_BR='+'; B_H='-'; B_V='|'; B_ML='+'; B_MR='+'; MARK='>'
fi



# ---------- Terminal Handling ---------
IN_TUI=0
STTY_SAVED=""

# it will wave e terminal config and get terminal ready for Terminal User Interface
term_eneter() {
    STTY_SAVED="$(stty -g 2>/dev/null)"
    stty -echo 2>/dev/null
    printf '%s' "${ESC}[?1049h${ESC}[?25l"
    IN_TUI=1
}


term_leave() {
    printf '%s' "${C_RESET}${ESC}[?25h${ESC}[?1049l"
    if [[ -n "$STTY_SAVED" ]]; then
        stty "$STTY_SAVED" 2>/dev/null
    else
        stty echo 2>/dev/null
    fi
    IN_TUI=0
}


clean_up() {
    if (( IN_TUI )); then
        term_leave
    fi       
}

trap cleanup EXIT
trap 'exit 130' INT TERM HUP


ROWS=24
COLS=80



get_size() {
    local sz
    sz="$(stty size 2>/dev/null)"
    if [[ "$sz" =~ ^([0-9]+)\ ([0-9]+)$ ]]; then
    ROWS="${BASH_REMATCH[1]}"
    COLS="${BASH_REMATCH[2]}"
    fi

}



# Fixed-width box

BOX_W=72
TW=68

calc_layout() {
    get_size
    BOX_W=72
    if (( BOX_W > COLS - 4 )); then
        BOX_W=$(( COLS - 4))
    fi
    TW=$(( BOX_W - 4))
}



# ---------- String helpers (results are returned in REPLY) ----------



# make spaces 
spaces() {
    local n="$1"
    (( n < 0 )) && '%*s' "$n" ''
    printf -v REPLY '%*s' "$n" ''

}



# Truncate if a lengh of string get more than a specific  lengh if will short that

trunc() {
    
    
    
    REPLY="$1"
    
    local w="$2"
    (( w < 1 )) && w=1
    
    
    
    if (( ${#REPLY} > w )); then
        if (( w > 3 )); then
            REPLY="${REPLY:0:w-3}..."
        else
            REPLY="${REPLY:0:w}"
        fi
    fi

}



# Pad Right fill text in right with space for sorting columns 
padr() {
	local s="$1" n=$(( $2 - ${#1} ))
	spaces "$n"
	REPLY="$s$REPLY"
}



# shorten a path from the left
fit_path() {


	
    REPLY="$1"
	
    local w="$2"
	(( w < 1 )) && w=1
	if (( ${#REPLY} > w )); then
		if (( w > 3 )); then
			REPLY="...${REPLY: -$(( w - 3 ))}"
		else
			REPLY="${REPLY: -$w}"
		fi
	fi
}



shq() {
	if [[ "$1" == *[\"\$\`\\]* || "$1" == *$'\n'* ]]; then
		printf '%q' "$1"
	else
		printf '"%s"' "$1"
	fi
}



normalize_path() {
	local p="$1"
	p="${p/#\~/$REAL_HOME}"
	[[ "$p" == /* ]] || p="$PWD/$p"
	realpath -m -- "$p"
}



# give ownership of the file back to realuser not root [runs with sudo]
fix_owner() {
	if [[ $EUID -eq 0 && -n "${SUDO_USER:-}" ]]; then
		chown "$SUDO_USER":"$(id -gn "$SUDO_USER")" "$@" 2>/dev/null || true
	fi
}


# ------------ Keyboard ------------

KEY=""
KEY_CHAR=""


# read key
read_key() {
    local mode="${1:-nav}" ch  s1 s2 s3 rc
    KEY=""
    KEY_CHAR=""

    IFS= read -rsn1 -t 0.4 ch
    rc=$?

    if (( rc > 128 )); then KEY=TIMEOUT; return ; fi
    if (( rc != 0 )); then KEY=EOF; return; fi

    case  "$ch" in
        $'\e')
            if IFS= read -rsn1 -t 0.05 s1; then
                if [[ "$s1" == "[" || "$s1" == "0" ]]; then
                    IFS= read -rsn1 -t 0.05 s2
                    case "$s2" in
                        A) KEY=UP ;;
                        B) KEY=DOWN ;;
                        C) KEY=RIGHT ;;
                        D) KEY=LEFT ;;
                        E) KEY=HOME ;;
                        F) KEY=END ;;
                        [0-9])
                            IFS= read -rsn1 -t 0.05 s3
                            case "$2" in 
                                1|7) KEY=HOME ;;
                                4|8) KEY=END ;;
                                3) KEY=DELETE ;;
                                5) KEY=PGUP ;;
                                6) KEY=PGDN ;;
                                *) KEY=OTHER ;;
                            esac
                            ;;
                        *) KEY=OTHER ;;
                    esac
                else
                    KEY=OTHER
                fi
            else
                KEY=ESC
            fi
            ;;
        "")     KEY=ENTER ;;
        $'\x7f'|$'\b')      KEY=BACKSPACE ;;
        $'\t')              KEY=TAB ;;
        $'\x15')            KEY=CLEAR ;;
        *)

            if [[ "$mode" == "text" ]]; then
                if [[ "$ch" =~ [[:cntrl:]] ]]; then
                    KEY=OTHER
                else
                    KEY=CHAR
                    KEY_CHAR="$ch"
                fi
            else
                case "$ch" in
                    q|Q) KEY=QUIT ;;
                    j|J) KEY=DOWN ;;
                    k|K) KEY=UP ;;
                    .) KEY=DOT
                    *)
                esac
            fi
            ;;
    esac
}




# ---------- Menu Engine ----------

MENU_TITLE=""
MENU_INFO=()
MENU_ITEMS=()
MENU_FOOTER=""
MENU_CHOICE=-1
MENU_KEY=""
ACT=()
SEL=0
TOP=0
VIS=1
INPUT_MODE=0
INPUT_BUF=""
INPUT_POS=0

draw_menu() {
    calc_layout

    local n=${#MENU_ITEMS[@]} ninfo=${#MENU_INFO[@]}
    local blank=0
    (( ninfo > 0 )) && blank=1
    local fixed=$(( 6 + ninfo + blank ))
    local maxv=$(( ROWS - 2 - fixed ))

	if (( BOX_W < 40 || maxv < 1 )); then
		printf '%s' "${C_SCREEN}${ESC}[2J${ESC}[1;1HTerminal too small - please enlarge the window.${C_RESET}"
		VIS=1
		return
	fi
	VIS=$n
	
    (( VIS > maxv )) && VIS=$maxv
	(( SEL < TOP )) && TOP=$SEL
	
    (( SEL >= TOP + VIS )) && TOP=$(( SEL - VIS + 1 ))
	(( TOP < 0 )) && TOP=0

	local H=$(( fixed + VIS ))
	
    local r0=$(( (ROWS - H) / 2 + 1 ))
	local c0=$(( (COLS - BOX_W) / 2 + 1 ))
	
    local r=$r0 i line text lp rp pos avail sp hl lsp rsp
	local out="${C_SCREEN}${ESC}[2J"

	printf -v hl '%*s' $(( BOX_W - 2 )) ''
	hl="${hl// /$B_H}"

	# shadow
	if [[ -n "$C_SHADOW" ]] && (( c0 + BOX_W + 1 <= COLS && r0 + H <= ROWS )); then
		for (( i = r0 + 1; i < r0 + H; i++ )); do
			out+="${ESC}[${i};$(( c0 + BOX_W ))H${C_SHADOW}  "
		done
		printf -v sp '%*s' "$BOX_W" ''
		out+="${ESC}[$(( r0 + H ));$(( c0 + 2 ))H${C_SHADOW}${sp}"
	fi

	# border
	out+="${ESC}[${r};${c0}H${C_BOX}${B_TL}${hl}${B_TR}"
	(( r++ ))

	# title
	trunc "$MENU_TITLE" "$TW"
	text="$REPLY"
	lp=$(( (TW - ${#text}) / 2 ))
	rp=$(( TW - ${#text} - lp ))
	spaces "$lp"; lsp="$REPLY"
	spaces "$rp"; rsp="$REPLY"
	out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${lsp}${TITLE_COLOR}${text}${C_BOX}${rsp} ${B_V}"
	(( r++ ))

	# separator
	out+="${ESC}[${r};${c0}H${C_BOX}${B_ML}${hl}${B_MR}"
	(( r++ ))

	# info lines
	for line in "${MENU_INFO[@]}"; do
		trunc "$line" "$TW"
		padr "$REPLY" "$TW"
		out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${REPLY} ${B_V}"
		(( r++ ))
	done
	if (( blank )); then
		spaces "$TW"
		out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${REPLY} ${B_V}"
		(( r++ ))
	fi

	# items
	for (( i = TOP; i < TOP + VIS; i++ )); do
		if (( INPUT_MODE )); then
			local fw=$(( TW - 1 )) start=0 vis cpos before cch after used
			(( INPUT_POS > fw - 1 )) && start=$(( INPUT_POS - fw + 1 ))
			vis="${INPUT_BUF:start:fw}"
			cpos=$(( INPUT_POS - start ))
			before="${vis:0:cpos}"
			cch="${vis:cpos:1}"
			after="${vis:cpos+1}"
			[[ -z "$cch" ]] && cch=" "
			used=$(( ${#before} + 1 + ${#after} ))
			spaces $(( TW - used ))
			out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${C_INPUT}${before}${ESC}[7m${cch}${ESC}[27m${after}${REPLY}${C_BOX} ${B_V}"
		else
			if (( i == SEL )); then
				text="$MARK ${MENU_ITEMS[i]}"
			else
				text="  ${MENU_ITEMS[i]}"
			fi
			trunc "$text" "$TW"
			padr "$REPLY" "$TW"
			if (( i == SEL )); then
				out+="${ESC}[${r};${c0}H${C_BOX}${B_V}${C_SEL} ${REPLY} ${C_BOX}${B_V}"
			else
				out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${REPLY} ${B_V}"
			fi
		fi
		(( r++ ))
	done

	# separator
	out+="${ESC}[${r};${c0}H${C_BOX}${B_ML}${hl}${B_MR}"
	(( r++ ))

	# footer (with a position indicator when the list scrolls)
	if (( n > VIS && ! INPUT_MODE )); then
		pos="[$(( SEL + 1 ))/$n]"
		avail=$(( TW - ${#pos} - 1 ))
		trunc "$MENU_FOOTER" "$avail"
		padr "$REPLY" "$avail"
		text="$REPLY $pos"
	else
		trunc "$MENU_FOOTER" "$TW"
		padr "$REPLY" "$TW"
		text="$REPLY"
	fi
	out+="${ESC}[${r};${c0}H${C_BOX}${B_V} ${text} ${B_V}"
	(( r++ ))

	# bottom border
	out+="${ESC}[${r};${c0}H${C_BOX}${B_BL}${hl}${B_BR}${C_RESET}"

	printf '%s' "$out"
}

# menu_run 
menu_run() {
	SEL="${1:-0}"
	TOP=0
	local n=${#MENU_ITEMS[@]} sz_last
	MENU_CHOICE=-1
	MENU_KEY=""
	(( SEL >= n )) && SEL=$(( n - 1 ))
	(( SEL < 0 )) && SEL=0

	draw_menu
	sz_last="$ROWS $COLS"

	while true; do
		read_key nav
		case "$KEY" in
			UP)    SEL=$(( (SEL + n - 1) % n )) ;;
			DOWN)  SEL=$(( (SEL + 1) % n )) ;;
			HOME)  SEL=0 ;;
			END)   SEL=$(( n - 1 )) ;;
			PGUP)  SEL=$(( SEL - VIS )); (( SEL < 0 )) && SEL=0 ;;
			PGDN)  SEL=$(( SEL + VIS )); (( SEL > n - 1 )) && SEL=$(( n - 1 )) ;;
			ENTER|RIGHT)
				MENU_CHOICE=$SEL
				MENU_KEY=$KEY
				return 0
				;;
			ESC|QUIT|LEFT|BACKSPACE|DOT)
				MENU_CHOICE=-1
				MENU_KEY=$KEY
				return 0
				;;
			EOF)
				MENU_CHOICE=-1
				MENU_KEY=QUIT
				return 0
				;;
			TIMEOUT)
				get_size
				if [[ "$ROWS $COLS" != "$sz_last" ]]; then
					sz_last="$ROWS $COLS"
				else
					continue
				fi
				;;
			*) continue ;;
		esac
		draw_menu
	done
}

# message box for  TITLE KIND(err|ok|info) TEXT
message_box() {
	local title="$1" kind="$2" text="$3"
	calc_layout
	MENU_TITLE="$title"
	case "$kind" in
		err) TITLE_COLOR="$C_TITLE_ERR" ;;
		ok)  TITLE_COLOR="$C_TITLE_OK" ;;
		*)   TITLE_COLOR="$C_TITLE_DEFAULT" ;;
	esac
	mapfile -t MENU_INFO < <(printf '%s\n' "$text" | fold -s -w "$TW")
	MENU_ITEMS=("OK")
	MENU_FOOTER="Enter: close"
	menu_run 0
	TITLE_COLOR="$C_TITLE_DEFAULT"
}

# confirm TITLE TEXT returns 0 for "Yes"
confirm() {
	calc_layout
	MENU_TITLE="$1"
	mapfile -t MENU_INFO < <(printf '%s\n' "$2" | fold -s -w "$TW")
	MENU_ITEMS=("No, cancel" "Yes, continue")
	MENU_FOOTER="Up/Down: move   Enter: select"
	menu_run 0
	(( MENU_CHOICE == 1 ))
}

# edit_line TITLE LABEL DEFAULT
edit_line() {
	local title="$1" label="$2" buf="${3:-}" pos cp x q rc=0
	local -a matches
	pos=${#buf}

	calc_layout
	MENU_TITLE="$title"
	mapfile -t MENU_INFO < <(printf '%s\n' "$label" | fold -s -w "$TW")
	MENU_ITEMS=("")
	MENU_FOOTER="Enter: accept  Esc: cancel  Tab: complete  Ctrl-U: clear"
	INPUT_MODE=1
	SEL=0
	TOP=0

	while true; do
		INPUT_BUF="$buf"
		INPUT_POS=$pos
		draw_menu
		read_key text
		case "$KEY" in
			ENTER)     INPUT_RESULT="$buf"; rc=0; break ;;
			ESC|EOF)   INPUT_RESULT="";     rc=1; break ;;
			LEFT)      (( pos > 0 )) && (( pos-- )) ;;
			RIGHT)     (( pos < ${#buf} )) && (( pos++ )) ;;
			HOME)      pos=0 ;;
			END)       pos=${#buf} ;;
			CLEAR)     buf=""; pos=0 ;;
			BACKSPACE)
				if (( pos > 0 )); then
					buf="${buf:0:pos-1}${buf:pos}"
					(( pos-- ))
				fi
				;;
			DELETE)
				if (( pos < ${#buf} )); then
					buf="${buf:0:pos}${buf:pos+1}"
				fi
				;;
			TAB)
				if [[ -n "$buf" ]]; then
					q="${buf/#\~/$REAL_HOME}"
					mapfile -t matches < <(compgen -d -- "$q" 2>/dev/null)
					if (( ${#matches[@]} == 1 )); then
						buf="${matches[0]}/"
						pos=${#buf}
					elif (( ${#matches[@]} > 1 )); then
						cp="${matches[0]}"
						for x in "${matches[@]}"; do
							while [[ "$x" != "$cp"* ]]; do cp="${cp%?}"; done
						done
						if (( ${#cp} > ${#q} )); then
							buf="$cp"
							pos=${#buf}
						fi
					fi
				fi
				;;
			CHAR)
				buf="${buf:0:pos}${KEY_CHAR}${buf:pos}"
				(( pos++ ))
				;;
		esac
	done

	INPUT_MODE=0
	return $rc
}





