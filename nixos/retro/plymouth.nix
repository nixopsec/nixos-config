# The phosphor Plymouth theme: boot splash and disk unlock screen of the retro rice.
# plymouth.py bakes the glyphs and pieces, plymouth.script lays them out.
{
  pkgs,
  palette,
  host,
  volume,
}:

let
  font = "${pkgs.glasstty-ttf}/share/fonts/truetype/Glass_TTY_VT220.ttf";
  python = pkgs.python3.withPackages (ps: [ ps.pillow ]);
  config = pkgs.writeText "phosphor-plymouth.json" (
    builtins.toJSON {
      inherit palette host volume;
    }
  );
in
pkgs.runCommand "phosphor-plymouth-theme"
  {
    nativeBuildInputs = [
      python
      pkgs.imagemagick
    ];
  }
  ''
    theme=$out/share/plymouth/themes/phosphor
    mkdir -p $theme
    cd $theme

    # The GRUB backdrop without its scanlines: the script scales the glow to the
    # screen and tiles the raster over it unscaled, so the lines stay 1px sharp.
    magick -size 1920x1080 radial-gradient:'${palette.panel}'-'${palette.bg}' PNG24:glass.png
    magick -size 1x3 xc:none -fill '#0000004d' -draw 'point 0,2' PNG32:scan.png

    python3 -I ${./plymouth.py} $theme ${font} ${./plymouth.script} ${config}

    cat > phosphor.plymouth <<EOF
    [Plymouth Theme]
    Name=Phosphor
    Description=Boot splash and disk unlock screen of the retro rice.
    ModuleName=script

    [script]
    ImageDir=$theme
    ScriptFile=$theme/phosphor.script
    EOF
  ''
