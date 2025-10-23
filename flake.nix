{
	description = "'Rogue Like' project development setup";

	inputs = {
		nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
	};

	outputs = { self, nixpkgs }: 
		let
			system = "x86_64-linux";
			pkgs = nixpkgs.legacyPackages.${system};
		in {
			devShells.${system}.default = pkgs.mkShell {
				buildInputs = with pkgs; [
					zig
					zls
					libGL
					wayland
					xorg.libXi
					xorg.libXcursor
					xorg.libXrandr
					xorg.libX11
					xorg.xorgproto
					xorg.libXinerama
					xorg.libXres
					xorg.libXext
					xorg.libxcb
				];

				shellHook = ''
					tmux new-session \; \
						send-keys "nvim +Yazi" C-m
				'';
			};
		};
}
