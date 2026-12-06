pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Spotify, as the music screen (MusicScreen.qml) sees it: the track, a live
// spectrum of the audio output from cava, and lyrics from LRCLIB (lrclib.net),
// time-synced when the database has them.
Singleton {
    id: root

    readonly property var player: Mpris.players.values.find(p => /spotify/i.test(p.identity) || /spotify/i.test(p.dbusName)) ?? null

    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string album: player?.trackAlbum ?? ""
    // Seconds.
    readonly property real length: player?.length ?? 0
    readonly property real position: player?.position ?? 0

    // The wallpaper shows the music screen while Spotify plays, and for a
    // minute after a pause so skipping or a short break doesn't flip it back.
    readonly property bool active: player !== null && title !== "" && (playing || linger.running)

    onPlayingChanged: playing ? linger.stop() : linger.restart()

    Timer {
        id: linger

        interval: 60000
    }

    // MPRIS only announces jumps in position, so ask for it while it moves.
    Timer {
        interval: 100
        repeat: true
        running: root.active && root.playing
        onTriggered: root.player.positionChanged()
    }

    // ---- spectrum ----------------------------------------------------------

    readonly property int bands: Config.spectrum.bands
    // 0..1 per band, low frequencies first, and each band's held peak.
    property var levels: []
    property var peaks: []
    property var _hold: []
    property var _fall: []

    function frame(line) {
        const raw = line.split(";");
        const old = peaks;
        const hold = _hold;
        const fall = _fall;
        const lv = new Array(bands);
        const pk = new Array(bands);
        for (let i = 0; i < bands; i++) {
            const v = Math.min(1, (Number(raw[i]) || 0) / 1000);
            let p = old[i] ?? 0;
            if (v >= p) {
                // Hold the peak for a third of a second, then let it drop.
                p = v;
                hold[i] = 20;
                fall[i] = 0;
            } else if (hold[i] > 0) {
                hold[i]--;
            } else {
                fall[i] = (fall[i] ?? 0) + 0.0015;
                p = Math.max(v, p - fall[i]);
            }
            lv[i] = v;
            pk[i] = p;
        }
        levels = lv;
        peaks = pk;
    }

    Process {
        running: root.active
        command: Config.cava
        stdout: SplitParser {
            onRead: line => root.frame(line)
        }
        onRunningChanged: {
            if (!running) {
                root.levels = [];
                root.peaks = [];
            }
        }
    }

    // ---- lyrics ------------------------------------------------------------

    // [{ t: seconds, text }], in order. Without timestamps (`synced` false)
    // they scroll at an even pace through the track instead.
    property var lines: []
    property bool synced: false
    // "", "search", "ready", "instrumental", "missing" or "offline"
    property string lyricsState: ""

    readonly property int lineIndex: {
        if (lines.length === 0)
            return -1;
        if (!synced)
            return length > 0 ? Math.min(lines.length - 1, Math.floor(position / length * lines.length)) : 0;
        // A little ahead of the beat, so a line is up as it starts being sung.
        const t = position + 0.2;
        let i = -1;
        while (i + 1 < lines.length && lines[i + 1].t <= t)
            i++;
        return i;
    }

    readonly property string trackKey: active ? artist + "\n" + title : ""
    property string _key: ""
    property var _cache: ({})

    // Metadata arrives a field at a time; let it settle before asking.
    onTrackKeyChanged: lookup.restart()

    Timer {
        id: lookup

        interval: 500
        onTriggered: root.fetchLyrics()
    }

    function fetchLyrics() {
        const key = trackKey;
        if (key === "" || (key === _key && lyricsState !== "offline"))
            return;
        _key = key;
        if (_cache[key])
            return show(_cache[key]);

        lines = [];
        synced = false;
        lyricsState = "search";
        // An exact match needs the album and the length; otherwise search.
        if (album !== "" && length > 0)
            request(key, "get", {
                track_name: title,
                artist_name: artist,
                album_name: album,
                duration: Math.round(length)
            });
        else
            search(key);
    }

    // Spotify tacks versions onto titles ("Song - Remastered 2011",
    // "Song (feat. X)"); the database usually files them under the bare name.
    function search(key) {
        const bare = title.replace(/\s+-\s+.*$/, "").replace(/\s*[(\[][^)\]]*\b(feat|with|remaster|version|edit|mix|live|mono|stereo)\b[^)\]]*[)\]]/gi, "").trim();
        request(key, "search", {
            track_name: bare || title,
            artist_name: artist
        });
    }

    // curl prints the body, then the HTTP status on a line of its own (000
    // when there is no answer at all).
    function request(key, endpoint, params) {
        const command = [Config.curl, "-sG", "--max-time", "15", "-A", "phosphor-shell (quickshell)", "-w", "\n%{http_code}"];
        for (const name in params)
            command.push("--data-urlencode", name + "=" + params[name]);
        command.push("https://lrclib.net/api/" + endpoint);
        job.createObject(root, {
            key,
            endpoint,
            command
        });
    }

    function answer(key, endpoint, out) {
        if (key !== _key)
            return;
        const cut = out.lastIndexOf("\n");
        const status = Number(out.slice(cut + 1)) || 0;
        let data = null;
        try {
            if (status === 200)
                data = JSON.parse(out.slice(0, cut));
        } catch (e) {}

        if (endpoint === "get" && data && (data.syncedLyrics || data.plainLyrics || data.instrumental))
            return store(key, data, false);
        if (endpoint === "get" && status !== 0)
            return search(key);
        if (endpoint === "search" && Array.isArray(data)) {
            // Timings only line up with the same cut of the song, so synced
            // lyrics from a different length are shown unsynced.
            const close = r => length <= 0 || Math.abs((r.duration ?? 0) - length) <= 3;
            const exact = data.find(r => close(r) && r.syncedLyrics) ?? data.find(r => close(r) && (r.plainLyrics || r.instrumental));
            return store(key, exact ?? data.find(r => r.plainLyrics) ?? null, !exact);
        }
        lyricsState = "offline";
    }

    function store(key, record, plainOnly) {
        let entry = {
            state: "missing",
            synced: false,
            lines: []
        };
        if (record?.syncedLyrics && !plainOnly) {
            entry = {
                state: "ready",
                synced: true,
                lines: parseLrc(record.syncedLyrics)
            };
        } else if (record?.plainLyrics) {
            entry = {
                state: "ready",
                synced: false,
                lines: record.plainLyrics.split("\n").map(s => s.trim()).filter(s => s !== "").map(text => ({
                            t: 0,
                            text
                        }))
            };
        } else if (record?.instrumental) {
            entry.state = "instrumental";
        }
        if (Object.keys(_cache).length > 200)
            _cache = {};
        _cache[key] = entry;
        show(entry);
    }

    function show(entry) {
        lines = entry.lines;
        synced = entry.synced;
        lyricsState = entry.lines.length > 0 ? entry.state : entry.state === "ready" ? "missing" : entry.state;
    }

    // "[01:02.34]line" -> { t: 62.34, text: "line" }. A line can carry several
    // timestamps when it repeats. Empty lines are kept: they are the breaks.
    function parseLrc(lrc) {
        const out = [];
        const stamp = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
        for (const raw of lrc.split("\n")) {
            const text = raw.replace(/\[[^\]]*\]/g, "").trim();
            stamp.lastIndex = 0;
            let m;
            while ((m = stamp.exec(raw)) !== null)
                out.push({
                    t: Number(m[1]) * 60 + Number(m[2]),
                    text
                });
        }
        out.sort((a, b) => a.t - b.t);
        // Something to show before the first line comes in.
        if (out.length > 0 && out[0].t > 1)
            out.unshift({
                t: 0,
                text: ""
            });
        return out;
    }

    // One curl per request, so an answer always knows which track it was for.
    Component {
        id: job

        Process {
            id: proc

            property string key
            property string endpoint

            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    root.answer(proc.key, proc.endpoint, text);
                    proc.destroy();
                }
            }
        }
    }
}
