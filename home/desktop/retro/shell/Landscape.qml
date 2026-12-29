import QtQuick

// A vector landscape at dusk, drawn the way an old arcade monitor would:
// stars, a banded sun setting between wireframe ridges, and a grid floor
// running out to the horizon. It never changes, so it is painted once per resize.
Canvas {
    id: root

    // Fixed seed: the same stars and ridges every login.
    property int seed: 1986
    // Height of the horizon, as a fraction of the screen.
    property real horizon: 0.64
    // The sun and the mountains. Without them it is an empty stage: sky,
    // stars and the grid floor (the music screen puts its spectrum there).
    property bool scenery: true

    enabled: false

    // mulberry32, a tiny seeded PRNG.
    function random(seed) {
        let a = seed >>> 0;
        return () => {
            a = (a + 0x6D2B79F5) | 0;
            let t = Math.imul(a ^ (a >>> 15), 1 | a);
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }

    function smoothstep(a, b, x) {
        const t = Math.max(0, Math.min(1, (x - a) / (b - a)));
        return t * t * (3 - 2 * t);
    }

    // Alternating peaks and valleys. `middle` scales them down towards the
    // centre, so the sun sets in a gap between the ranges.
    function ridge(rand, w, hy, step, maxHeight, middle) {
        const points = [];
        let peak = false;
        for (let x = -step; x < w + 2 * step; x += step * (0.7 + 0.6 * rand())) {
            const edge = Math.abs(x / w - 0.5) * 2;
            const envelope = middle + (1 - middle) * smoothstep(0.1, 0.9, edge);
            const height = maxHeight * envelope * (peak ? 0.65 + 0.35 * rand() : 0.15 + 0.3 * rand());
            points.push({
                x: x,
                y: hy - height,
                peak: peak
            });
            peak = !peak;
        }
        return points;
    }

    // A solid silhouette, so it hides whatever is behind it, outlined in phosphor.
    function drawRidge(ctx, points, hy, color) {
        ctx.beginPath();
        ctx.moveTo(points[0].x, hy);
        for (const p of points)
            ctx.lineTo(p.x, p.y);
        ctx.lineTo(points[points.length - 1].x, hy);
        ctx.closePath();
        ctx.fillStyle = Theme.bg;
        ctx.fill();

        ctx.beginPath();
        ctx.moveTo(points[0].x, points[0].y);
        for (const p of points)
            ctx.lineTo(p.x, p.y);
        ctx.lineJoin = "round";
        ctx.strokeStyle = Theme.alpha(color, 0.12);
        ctx.lineWidth = 5;
        ctx.stroke();
        ctx.strokeStyle = color;
        ctx.lineWidth = 1.5;
        ctx.stroke();
    }

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.reset();
        if (w <= 0 || h <= 0)
            return;

        const rand = random(seed);
        const hy = Math.round(h * horizon);
        const depth = h - hy;
        const cx = w / 2;
        const r = Math.round(h * 0.22);
        const cy = hy + Math.round(r * 0.12);

        // Sky: black overhead, lit by the sun towards the horizon.
        const sky = ctx.createLinearGradient(0, 0, 0, hy);
        sky.addColorStop(0, Theme.alpha(Theme.fg, 0));
        sky.addColorStop(0.45, Theme.alpha(Theme.fg, 0.015));
        sky.addColorStop(1, Theme.alpha(Theme.fg, 0.11));
        ctx.fillStyle = sky;
        ctx.fillRect(0, 0, w, hy);

        // Stars, thinning out towards the horizon and kept clear of the sun.
        const stars = Math.round(w * hy / 5500);
        for (let i = 0; i < stars; i++) {
            const x = Math.round(rand() * w);
            const y = Math.round(Math.pow(rand(), 1.4) * (hy - 30));
            const a = 0.25 + 0.65 * rand() * rand();
            const bright = rand() < 0.06;
            if (scenery && Math.hypot(x - cx, y - cy) < r + 30)
                continue;
            if (bright) {
                ctx.fillStyle = Theme.alpha(Theme.hot, 0.3);
                ctx.fillRect(x - 4, y, 9, 1);
                ctx.fillRect(x, y - 4, 1, 9);
                ctx.fillStyle = Theme.alpha(Theme.hot, 0.95);
                ctx.fillRect(x - 1, y, 3, 1);
                ctx.fillRect(x, y - 1, 1, 3);
            } else {
                ctx.fillStyle = Theme.alpha(Theme.fg, a);
                ctx.fillRect(x, y, 1, 1);
            }
        }

        // Halo around the sun.
        if (scenery) {
            const halo = ctx.createRadialGradient(cx, cy, r * 0.8, cx, cy, r * 2.4);
            halo.addColorStop(0, Theme.alpha(Theme.fg, 0.16));
            halo.addColorStop(1, Theme.alpha(Theme.fg, 0));
            ctx.fillStyle = halo;
            ctx.fillRect(0, 0, w, hy);

            // The sun: solid on top, then slats that widen as it sinks.
            ctx.save();
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, 2 * Math.PI);
            ctx.closePath();
            ctx.clip();
            const sun = ctx.createLinearGradient(0, cy - r, 0, hy);
            sun.addColorStop(0, Theme.alpha(Theme.hot, 0.95));
            sun.addColorStop(0.5, Theme.alpha(Theme.fg, 0.9));
            sun.addColorStop(1, Theme.alpha(Theme.mid, 0.8));
            ctx.fillStyle = sun;
            let y = Math.round(cy - r * 0.6);
            ctx.fillRect(cx - r, cy - r, 2 * r, y - (cy - r));
            let gap = 2;
            let band = r * 0.1;
            while (true) {
                y += Math.round(gap);
                if (y >= hy)
                    break;
                const b = Math.min(Math.max(2, Math.round(band)), hy - y);
                ctx.fillRect(cx - r, y, 2 * r, b);
                y += b;
                gap *= 1.35;
                band *= 0.8;
            }
            ctx.restore();
        }

        // Floor: a faint glow along the ground, then the grid.
        const floor = ctx.createLinearGradient(0, hy, 0, h);
        floor.addColorStop(0, Theme.alpha(Theme.fg, 0.1));
        floor.addColorStop(0.3, Theme.alpha(Theme.fg, 0.03));
        floor.addColorStop(1, Theme.alpha(Theme.fg, 0));
        ctx.fillStyle = floor;
        ctx.fillRect(0, hy, w, depth);

        // Rails run to the vanishing point and fade out before they reach it.
        // There are enough of them to cover the screen down to 8px under the horizon.
        const spacing = w / 14;
        const rails = Math.ceil(cx * depth / (spacing * 8));
        for (const [lineWidth, a] of [[4, 0.1], [1.2, 0.55]]) {
            const fade = ctx.createLinearGradient(0, hy, 0, h);
            fade.addColorStop(0, Theme.alpha(Theme.fg, 0));
            fade.addColorStop(0.3, Theme.alpha(Theme.fg, a * 0.4));
            fade.addColorStop(1, Theme.alpha(Theme.fg, a));
            ctx.strokeStyle = fade;
            ctx.lineWidth = lineWidth;
            ctx.beginPath();
            for (let i = -rails; i <= rails; i++) {
                ctx.moveTo(cx, hy);
                ctx.lineTo(cx + i * spacing, h);
            }
            ctx.stroke();
        }

        // Cross lines in perspective: evenly spaced in depth, so they bunch up
        // towards the horizon. Stops once they are closer than 3px.
        for (let z = 1; ; z += 0.32) {
            const near = depth / z;
            if (near - depth / (z + 0.32) < 3)
                break;
            const ly = Math.round(hy + near);
            const a = 0.08 + 0.55 * near / depth;
            ctx.fillStyle = Theme.alpha(Theme.fg, a * 0.2);
            ctx.fillRect(0, ly - 1, w, 3);
            ctx.fillStyle = Theme.alpha(Theme.fg, a);
            ctx.fillRect(0, ly, w, 1);
        }

        if (scenery)
            drawMountains(ctx, rand, w, h, hy);

        // The horizon itself, overdriven.
        ctx.fillStyle = Theme.alpha(Theme.fg, 0.18);
        ctx.fillRect(0, hy - 2, w, 5);
        ctx.fillStyle = Theme.alpha(Theme.hot, 0.85);
        ctx.fillRect(0, hy, w, 1);

        // The tube is darker at the edges.
        const vignette = ctx.createRadialGradient(cx, h / 2, 0, cx, h / 2, Math.hypot(w, h) / 2);
        vignette.addColorStop(0, Qt.rgba(0, 0, 0, 0));
        vignette.addColorStop(0.6, Qt.rgba(0, 0, 0, 0));
        vignette.addColorStop(1, Qt.rgba(0, 0, 0, 0.6));
        ctx.fillStyle = vignette;
        ctx.fillRect(0, 0, w, h);
    }

    // Two mountain ranges, the far one dimmer. The near one gets creases
    // from each peak down to the ground on both faces for the wireframe look.
    function drawMountains(ctx, rand, w, h, hy) {
        const far = ridge(rand, w, hy, w / 28, h * 0.12, 0.2);
        drawRidge(ctx, far, hy, Theme.alpha(Theme.mid, 0.75));
        const near = ridge(rand, w, hy, w / 15, h * 0.2, 0.04);
        drawRidge(ctx, near, hy, Theme.fg);
        ctx.strokeStyle = Theme.alpha(Theme.fg, 0.35);
        ctx.lineWidth = 1;
        ctx.beginPath();
        for (let i = 1; i < near.length - 1; i++) {
            const p = near[i];
            if (!p.peak)
                continue;
            const span = near[i + 1].x - near[i - 1].x;
            ctx.moveTo(p.x, p.y);
            ctx.lineTo(p.x - span * (0.05 + 0.2 * rand()), hy);
            ctx.moveTo(p.x, p.y);
            ctx.lineTo(p.x + span * (0.05 + 0.2 * rand()), hy);
        }
        ctx.stroke();
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
}
