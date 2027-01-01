# llama.cpp's own CPU build, pinned. The one in nixpkgs 25.11 is too old for these models (it answers with an error), and
# compiling a newer one here would take the laptop a long time.
{
  stdenv,
  fetchurl,
  autoPatchelfHook,
  openssl,
}:
stdenv.mkDerivation {
  pname = "os-rise-helper-engine";
  version = "b13749";
  src = fetchurl {
    url = "https://github.com/ggml-org/llama.cpp/releases/download/b13749/llama-b13749-bin-ubuntu-x64.tar.gz";
    hash = "sha256-Eq1bZJepSex0kS4NOBQx3lssm58dIOfueKcFH4Jn4Og=";
  };
  nativeBuildInputs = [autoPatchelfHook];
  buildInputs = [stdenv.cc.cc.lib openssl];
  # Only the server; its parts for each kind of processor must lie beside it.
  installPhase = ''
    mkdir -p $out/libexec $out/bin
    cp -P llama-server *.so* LICENSE $out/libexec/
    ln -s ../libexec/llama-server $out/bin/llama-server
  '';
  dontStrip = true;
}
