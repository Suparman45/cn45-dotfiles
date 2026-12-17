# Mesa shader cache.
# Software rendering (LIBGL_ALWAYS_SOFTWARE) makes ALL applications slow, so it is
# only enabled on request: export CN45_SOFTWARE_GL=1
if [ "${CN45_SOFTWARE_GL:-0}" = 1 ]; then export LIBGL_ALWAYS_SOFTWARE=1; fi
export MESA_SHADER_CACHE_DIR="$HOME/.cache/mesa"
mkdir -p "$MESA_SHADER_CACHE_DIR"
