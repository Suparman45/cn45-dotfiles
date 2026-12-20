#!/usr/bin/env bash
# cn45 kvantum: the "Noctalia" theme is stored inside cn45.
# Widget shapes are copied from KvArcDark/KvArc, palette colors come from Noctalia.

cn45_kvantum_main() {
    local home="$CN45_DATA_DIR/kvantum"
    local out="$home/Noctalia" basedir="$home/base" colors="$home/colors.ini"
    local link="${XDG_CONFIG_HOME:-$HOME/.config}/Kvantum/Noctalia"
    local root="${KVANTUM_SHARE:-/usr/share/Kvantum}" base=KvArcDark src hex f

    [[ -r "$colors" ]] || { echo "[cn45] colors not generated yet: run noctalia msg templates-apply"; return 0; }
    hex="$(sed -n 's/^window\.color=#//p' "$colors")"
    if [[ "$hex" =~ ^[0-9a-fA-F]{6} ]]; then
        (( (16#${hex:0:2}*3 + 16#${hex:2:2}*6 + 16#${hex:4:2}) / 10 > 127 )) && base=KvArc
    fi

    mkdir -p "$basedir" "$out" "$(dirname "$link")"
    # copy the base theme into cn45 only once
    if [[ ! -r "$basedir/$base.kvconfig" ]]; then
        src="$root/KvArc"; [[ -r "$src/$base.kvconfig" ]] || src="$root/$base"
        [[ -r "$src/$base.kvconfig" ]] || { echo "[cn45] base theme $base not found" >&2; return 1; }
        for f in kvconfig svg; do cp "$src/$base.$f" "$basedir/"; done
    fi

    {
        awk '/^\[/ { skip = ($0 == "[GeneralColors]") }
             !skip && !/^text\.(normal|focus|press|toggle)\.color=/' "$basedir/$base.kvconfig"
        echo; cat "$colors"
    } > "$out/Noctalia.kvconfig.tmp"
    mv "$out/Noctalia.kvconfig.tmp" "$out/Noctalia.kvconfig"
    cp "$basedir/$base.svg" "$out/Noctalia.svg"

    # Kvantum only reads ~/.config/Kvantum, so link it there. Prefer a relative
    # target so a copied dotfiles tree or $HOME stays portable.
    [[ -d "$link" && ! -L "$link" ]] && mv "$link" "$link.old.$$"
    local target="$out"
    if cn45-has realpath; then
        target="$(realpath -m --relative-to="$(dirname "$link")" "$out")"
    fi
    ln -sfn "$target" "$link"
}
