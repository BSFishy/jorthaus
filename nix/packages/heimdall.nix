{ lib, buildGo127Module }:
buildGo127Module {
  pname = "heimdall";
  version = "0.1.0";
  src = ./heimdall;

  vendorHash = "sha256-fcolwoy/Aft/eS/9lgn22L4/z+A1ml4Pfq9FmRnAN+A=";
  subPackages = [ "." ];
  env.CGO_ENABLED = 0;

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    go test ./...
    go vet ./...
    runHook postCheck
  '';

  meta = {
    description = "Health-gated management of local anycast service addresses";
    mainProgram = "heimdall";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
