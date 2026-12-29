{
  description = "NixOS in MicroVMs";

  nixConfig = {
    extra-substituters = [ "https://microvm.cachix.org" ];
    extra-trusted-public-keys = [ "microvm.cachix.org-1:oXnBc6hRE3eX5rSYdRyMYXnfzcCxC7yKPTbZXALsqys=" ];
  };

  inputs.microvm = {
    url = "github:microvm-nix/microvm.nix";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      microvm,
    }:
    let
      system = "x86_64-linux";
      crosvmOvr = final: prev: {
        crosvm = prev.crosvm.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./crosvm/poisoning.patch ];
        });
      };
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ crosvmOvr ];
      };
    in
    {
      packages.${system} = {
        crosvm = pkgs.crosvm;
        leclanker = self.nixosConfigurations.leclanker.config.microvm.declaredRunner;
      };

      nixosConfigurations = {
        leclanker = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            microvm.nixosModules.microvm
            {
              nixpkgs.overlays = [ crosvmOvr ];

              boot.kernelModules = [ "virtio_gpu" ];
              boot.kernelPackages = pkgs.callPackage ./kernel/kernel.nix { };
              networking.hostName = "clanker";
              users.users.root.password = "toor";
              microvm = {
                mem = 40000;
                vcpu = 4;
                balloon = true;
                graphics.enable = false;
                # TODO: the sandbox should be turned on, check if virgl still
                # works with it being on.
                crosvm.extraArgs = [
                  "--disable-sandbox"
                  "--gpu"
                  # 32*1024^3
                  "backend=virglrenderer,context-types=virgl2:drm,pci-bar-size=34359738368"
                ];

                # mainly cause it is *fast* and the codebase is fairly sane
                hypervisor = "crosvm";
                optimize.enable = true;
                kernelParams = [
                  "slab_nomerge"
                  "hardened_usercopy=1"
                  "init_on_alloc=1"
                  "init_on_free=1"
                  "pti=on"
                  "randomize_kstack_offset=on"
                  "page_alloc.shuffle=1"
                  "nosmt"
                  "hash_pointers=always"
                  "iommu.passthrough=0"
                  "iommu.strict=1"
                  "proc_mem.force_override=ptrace"
                  "mitigations=auto,nosmt"
                  "kfence.sample_interval=100"
                  "vsyscall=none"
                  "vdso32=0"
                  "cfi=kcfi"
                  "oops=panic"
                  "debugfs=off"
                  "processor.max_cstate=2"
                ];

                vsock.cid = 8;
                # interfaces = [
                #   {
                #     type = "tap";
                #     id = "vm-legrep";
                #     mac = "02:00:00:00:00:02";
                #   }
                # ];

                shares = [
                  {
                    source = "/nix/store";
                    mountPoint = "/nix/.ro-store";
                    tag = "ro-store";
                    proto = "9p";
                  }

                  # {
                  #   source = "/home/micgor32/src/trees/linux-ups";
                  #   mountPoint = "/home/user/kernel";
                  #   tag = "kernel";
                  #   proto = "virtiofs";
                  # }
                  #
                  # {
                  #   source = "/home/micgor32/pivm";
                  #   mountPoint = "/home/user/.pi";
                  #   tag = "pi";
                  #   proto = "virtiofs";
                  # }
                  #
                  # {
                  #   source = "/home/micgor32/.ollama/models";
                  #   mountPoint = "/mnt/models";
                  #   tag = "ollama";
                  #   proto = "virtiofs";
                  # }

                ];
              };
            }
          ];
        };
      };
    };
}
