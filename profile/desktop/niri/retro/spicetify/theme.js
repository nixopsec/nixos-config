// Burns pictures into the phosphor. A monochrome tube can only show one
// colour, so every cover, avatar and canvas video goes through an SVG filter
// that throws away hue and maps brightness onto the palette's own ramp:
// bg -> dim -> mid -> fg -> hot. user.css applies it with `url(#phosphor)`.
(function phosphor() {
  const css = getComputedStyle(document.documentElement);
  const ramp = ["bg", "dim", "mid", "fg", "hot"].map((k) =>
    css.getPropertyValue(`--spice-rgb-${k}`).trim(),
  );

  // Spicetify's colours.css may not be applied yet this early.
  if (!document.body || ramp.some((c) => c === "")) {
    setTimeout(phosphor, 100);
    return;
  }

  const table = (i) =>
    ramp.map((c) => (Number(c.split(",")[i]) / 255).toFixed(4)).join(" ");

  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("aria-hidden", "true");
  svg.style.cssText = "position:absolute;width:0;height:0;overflow:hidden";
  svg.innerHTML = `
    <filter id="phosphor" color-interpolation-filters="sRGB">
      <feColorMatrix type="matrix" values="
        .2126 .7152 .0722 0 0
        .2126 .7152 .0722 0 0
        .2126 .7152 .0722 0 0
        0     0     0     1 0" />
      <!-- Covers are brighter than text; push their midtones down the tube. -->
      <feComponentTransfer>
        <feFuncR type="gamma" exponent="1.5" />
        <feFuncG type="gamma" exponent="1.5" />
        <feFuncB type="gamma" exponent="1.5" />
      </feComponentTransfer>
      <feComponentTransfer>
        <feFuncR type="table" tableValues="${table(0)}" />
        <feFuncG type="table" tableValues="${table(1)}" />
        <feFuncB type="table" tableValues="${table(2)}" />
      </feComponentTransfer>
    </filter>`;
  document.body.appendChild(svg);
})();
