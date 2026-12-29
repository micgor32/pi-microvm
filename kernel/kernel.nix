{ pkgs, lib, ... }:
let
  linux_hard = pkgs.linuxManualConfig {
      version = "7.3.6-hardened1";
      modDirVersion = "7.3.6-hardened1";  

      src = pkgs.fetchFromGitHub {
        owner = "anthraxx";
        repo = "linux-hardened";
        rev = "v7.3.6-hardened1";
        sha256 = "sha256-rN5JWED6W/1kRXkJvpTJdrDYkl/m9Ps23JUdC9PlCQU=";
      };

      configfile = ./defconfig;
      stdenv = pkgs.clangStdenv;
      features = {
        ia32Emulation = true;
      };
   };
in 
  lib.recurseIntoAttrs (pkgs.linuxPackagesFor linux_hard)
