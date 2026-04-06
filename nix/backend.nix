{pkgs, ...}:
pkgs.buildGoModule {
  pname = "iky";
  version = "0.1.0";

  src = ../back;

  vendorHash = "sha256-gR7P7Wcd7wojNkUz71vb2vvbbbQJF2QNnSld7WZ6moc=";

  env.CGO_ENABLED = "0";
  ldflags = ["-s" "-w"];

  meta = {
    description = "Iknowyou OSINT platform: backend API server";
    mainProgram = "server";
  };
}
