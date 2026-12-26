#!/usr/bin/env bash
# Recompilación opcional para distribuciones con un desfase entre Qt y Quickshell.
# Nunca escribe en /usr ni reemplaza el paquete de la distribución.
set -euo pipefail
umask 077
if [[ $# != 1 ]]; then
    echo "Uso: $0 CARPETA-NUEVA" >&2
    exit 2
fi
target=$(realpath -m "$1")
if [[ -e "$target" ]];then
    echo "Usa una carpeta de compilación nueva." >&2
    exit 2
fi
mkdir -p "$target"
cd "$target"
url=https://git.outfoxxed.me/quickshell/quickshell.git
revision=4f508be500dea6e5732cc3d50382a0048b17e7b1
git -c advice.detachedHead=false clone --single-branch --no-recurse-submodules --depth 1 --branch v0.3.2 "$url" fuente
[[ "$(git -C fuente rev-parse HEAD)" == "$revision" ]]
/usr/bin/cmake -S fuente -B objetos -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DDISTRIBUTOR="Xiuhcoatl local (DVG)" \
    -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG -D_FORTIFY_SOURCE=3 -fstack-protector-strong -fstack-clash-protection -fcf-protection -Wformat -Werror=format-security" \
    -DCMAKE_INSTALL_PREFIX="$target/local" -DVENDOR_CPPTRACE=OFF \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON -DCMAKE_AUTOGEN_PARALLEL=2
nice -n 16 /usr/bin/cmake --build objetos -j 3
/usr/bin/cmake --install objetos
exe="$target/local/bin/quickshell"
"$exe" --version --verbose | sed -n '1,3p'
echo "Motor disponible en $exe"
