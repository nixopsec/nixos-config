// Phosphor CRT for ghostty: curved glass, bloom, raster lines and a vignette.
// Static (no iTime), so ghostty only re-runs it when the terminal redraws.

const float CURVATURE = 0.035; // 0 is flat glass
const float BLOOM = 0.55; // glow bleeding off lit phosphor
const float RASTER = 0.18; // darkness between raster lines
const float VIGNETTE = 0.28;

vec2 bend(vec2 uv) {
    uv = uv * 2.0 - 1.0;
    uv *= 1.0 + CURVATURE * (uv.yx * uv.yx);
    return uv * 0.5 + 0.5;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 res = iResolution.xy;
    vec2 uv = bend(fragCoord / res);

    // Outside the curved glass is the dark bezel.
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    vec3 col = texture(iChannel0, uv).rgb;

    // Bloom: two rings of taps around the pixel.
    vec2 px = 1.0 / res;
    vec3 glow = vec3(0.0);
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.785398;
        vec2 d = vec2(cos(a), sin(a));
        glow += texture(iChannel0, uv + d * px * 2.0).rgb;
        glow += texture(iChannel0, uv + d * px * 5.0).rgb * 0.5;
    }
    col += glow / 12.0 * BLOOM;

    // Raster lines, two device pixels apart.
    col *= 1.0 - RASTER * step(1.0, mod(fragCoord.y, 2.0));

    // Edges of the tube are darker.
    vec2 v = uv * (1.0 - uv.yx);
    col *= pow(clamp(v.x * v.y * 16.0, 0.0, 1.0), VIGNETTE);

    fragColor = vec4(col, 1.0);
}
