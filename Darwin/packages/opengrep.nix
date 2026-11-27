{
  lib,
  stdenvNoCC,
  fetchurl,
}:

# Not in nixpkgs. Upstream ships one self-contained binary per platform; the
# hashes are the release asset digests published by GitHub.
let
  version = "2.1.0";
  assets = {
    aarch64-darwin = {
      name = "opengrep_osx_arm64";
      hash = "sha256-C+tgEhw/FwLAruNMCnygJZmQLxZnb1TkqV8xeDjxm90=";
    };
    x86_64-darwin = {
      name = "opengrep_osx_x86";
      hash = "sha256-QAm2+lxF4CeDW1SDfu33ql6n13jHep+Y8nz7xGOyoNo=";
    };
    aarch64-linux = {
      name = "opengrep_linux_aarch64";
      hash = "sha256-Or/IfWbyCO/RQ6G0CNSJr5NM6n2ZaKsfN9ygAfmIYJI=";
    };
    x86_64-linux = {
      name = "opengrep_linux_x86";
      hash = "sha256-1qaKhMAaPY7pM/YIR97PG00P13kaJoM7MrlZIrryiXQ=";
    };
  };
  asset =
    assets.${stdenvNoCC.hostPlatform.system}
      or (throw "opengrep: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
stdenvNoCC.mkDerivation {
  pname = "opengrep";
  inherit version;

  src = fetchurl {
    url = "https://github.com/opengrep/opengrep/releases/download/v${version}/${asset.name}";
    inherit (asset) hash;
  };

  dontUnpack = true;
  # Stripping or rewriting the binary would break its code signature.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/opengrep"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/opengrep" --version | grep -F "${version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "Open-source fork of the Semgrep static analysis engine";
    homepage = "https://github.com/opengrep/opengrep";
    license = lib.licenses.lgpl21Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames assets;
    mainProgram = "opengrep";
  };
}
