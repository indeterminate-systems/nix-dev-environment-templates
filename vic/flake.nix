{
  description = "Vic's Yen, Gebed, and Jujutsu tooling";

  inputs = {
    vix.url = "github:vic/vix";
    nixpkgs.follows = "vix/nixpkgs";
    yen.follows = "vix/yen";
    gebed.follows = "vix/gebed";
    jjui.follows = "vix/jjui";
    llm-agents.follows = "vix/llm-agents";
    jj-themes = {
      url = "github:vic/tinted-jjui";
      flake = false;
    };
    jj-nvim = {
      url = "github:vic/jj.nvim";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      vix,
      yen,
      gebed,
      jjui,
      llm-agents,
      jj-themes,
      jj-nvim,
    }:
    let
      eachSystem = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      lib = {
        inherit vix yen;
        nixpkgs = eachSystem (system: nixpkgs.legacyPackages.${system});
      };
      templates = yen.templates;

      packages = eachSystem (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          inherit (pkgs) josh;
          gebed = gebed.packages.${system}.default;
          jjui = jjui.packages.${system}.jjui;
          jj-themes = pkgs.runCommand "vic-jjui-themes" { } ''
            mkdir -p "$out/share/jjui"
            cp -r ${jj-themes}/themes "$out/share/jjui/themes"
          '';
          jj-nvim = pkgs.vimUtils.buildVimPlugin {
            pname = "jj.nvim";
            version = jj-nvim.shortRev;
            src = jj-nvim;
          };
        }
      );

      devShells = eachSystem (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          tools = self.packages.${system};
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              pkgs.git
              pkgs.jujutsu
              pkgs.jj-fzf
              tools.josh
              llm-agents.packages.${system}.beads-rust
              tools.gebed
              tools.jjui
              pkgs.nixfmt
            ];
          };
        }
      );

      formatter = eachSystem (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
