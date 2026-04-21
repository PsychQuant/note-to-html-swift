import Foundation
import NoteCore

/// Generates the HTML/CSS/JS player template.
public struct PlayerTemplate {
    /// Generate a full HTML document.
    /// - `audioSources`: if provided, uses these paths instead of embedded base64 data URIs.
    public static func fullDocument(
        title: String,
        noteJSON: String,
        note: ParsedNote,
        theme: NoteConverter.Theme,
        audioSources: [String]? = nil
    ) -> String {
        let audioJSON: String
        if let sources = audioSources {
            audioJSON = sources.map { "\"\($0)\"" }.joined(separator: ",")
        } else {
            let audioURIs = NoteConverter.audioDataURIs(from: note)
            audioJSON = audioURIs.map { "\"\($0)\"" }.joined(separator: ",")
        }
        let hasAudio = !note.recordings.isEmpty
        let hasSearch = note.handwritingIndex != nil
        let themeClass = theme == .dark ? "dark" : "light"

        return """
        <!DOCTYPE html>
        <html lang="zh-TW" class="\(themeClass)">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escapeHTML(title))</title>
        <style>
        \(css(theme: theme))
        </style>
        </head>
        <body>
        \(playerBody(hasAudio: hasAudio, hasSearch: hasSearch))
        <script>
        const NOTE_DATA = \(noteJSON);
        const AUDIO_URIS = [\(audioJSON)];
        \(playerJS(hasAudio: hasAudio))
        </script>
        </body>
        </html>
        """
    }

    /// Generate an HTML fragment (no DOCTYPE/head/body).
    public static func fragment(
        noteJSON: String,
        note: ParsedNote,
        theme: NoteConverter.Theme
    ) -> String {
        let audioURIs = NoteConverter.audioDataURIs(from: note)
        let audioJSON = audioURIs.map { "\"\($0)\"" }.joined(separator: ",")
        let hasAudio = !note.recordings.isEmpty
        let hasSearch = note.handwritingIndex != nil

        return """
        <style>\(css(theme: theme))</style>
        \(playerBody(hasAudio: hasAudio, hasSearch: hasSearch))
        <script>
        const NOTE_DATA = \(noteJSON);
        const AUDIO_URIS = [\(audioJSON)];
        \(playerJS(hasAudio: hasAudio))
        </script>
        """
    }

    // MARK: - HTML Body

    private static func playerBody(hasAudio: Bool, hasSearch: Bool) -> String {
        var html = "<div id=\"note-player\" class=\"note-player\">\n"
        html += "  <div class=\"toolbar\">\n"
        html += "    <div class=\"toolbar-left\">\n"
        if hasAudio {
            html += "      <button id=\"btn-play\" class=\"btn\" title=\"播放/暫停\">&#9654;</button>\n"
            html += "      <select id=\"speed-select\" class=\"speed-select\" title=\"播放速度\">\n"
            html += "        <option value=\"0.5\">0.5x</option>\n"
            html += "        <option value=\"1\" selected>1x</option>\n"
            html += "        <option value=\"1.5\">1.5x</option>\n"
            html += "        <option value=\"2\">2x</option>\n"
            html += "      </select>\n"
            html += "      <span id=\"time-display\" class=\"time-display\">0:00 / 0:00</span>\n"
        }
        html += "    </div>\n"
        html += "    <div class=\"toolbar-center\">\n"
        html += "      <button id=\"btn-prev\" class=\"btn\" title=\"上一頁\">&#9664;</button>\n"
        html += "      <span id=\"page-display\" class=\"page-display\">1 / 1</span>\n"
        html += "      <button id=\"btn-next\" class=\"btn\" title=\"下一頁\">&#9654;</button>\n"
        html += "    </div>\n"
        html += "    <div class=\"toolbar-right\">\n"
        if hasSearch {
            html += "      <input id=\"search-input\" type=\"text\" class=\"search-input\" placeholder=\"搜尋手寫文字...\" />\n"
        }
        html += "      <button id=\"btn-pdf\" class=\"btn\" title=\"下載 PDF\">&#x1F4E5;</button>\n"
        html += "      <button id=\"btn-fullscreen\" class=\"btn\" title=\"全螢幕\">&#x26F6;</button>\n"
        html += "    </div>\n"
        html += "  </div>\n"
        if hasAudio {
            html += "  <div class=\"progress-bar-container\">\n"
            html += "    <div id=\"progress-bar\" class=\"progress-bar\">\n"
            html += "      <div id=\"progress-fill\" class=\"progress-fill\"></div>\n"
            html += "    </div>\n"
            html += "  </div>\n"
        }
        html += "  <div id=\"canvas-container\" class=\"canvas-container\">\n"
        html += "    <canvas id=\"note-canvas\"></canvas>\n"
        html += "  </div>\n"
        html += "<div id=\"print-container\"></div>\n"
        html += "</div>\n"
        return html
    }

    // MARK: - CSS

    private static func css(theme: NoteConverter.Theme) -> String {
        let isDark = theme == .dark
        let bg = isDark ? "#1a1a2e" : "#f5f5f0"
        let fg = isDark ? "#e0e0e0" : "#333"
        let canvasBg = isDark ? "#2a2a3e" : "#fffef5"
        let toolbarBg = isDark ? "#16213e" : "#fff"
        let borderColor = isDark ? "#333" : "#ddd"
        let accentColor = "#4a90d9"

        return """
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { background: \(bg); color: \(fg); font-family: -apple-system, system-ui, sans-serif; }
        .note-player { display: flex; flex-direction: column; height: 100vh; }
        .toolbar { display: flex; align-items: center; justify-content: space-between; padding: 8px 16px; background: \(toolbarBg); border-bottom: 1px solid \(borderColor); gap: 12px; }
        .toolbar-left, .toolbar-center, .toolbar-right { display: flex; align-items: center; gap: 8px; }
        .btn { background: none; border: 1px solid \(borderColor); border-radius: 4px; padding: 4px 10px; cursor: pointer; color: \(fg); font-size: 14px; }
        .btn:hover { background: \(isDark ? "#333" : "#eee"); }
        .speed-select { background: \(toolbarBg); border: 1px solid \(borderColor); border-radius: 4px; padding: 4px; color: \(fg); font-size: 12px; }
        .time-display, .page-display { font-size: 13px; font-variant-numeric: tabular-nums; min-width: 80px; text-align: center; }
        .search-input { background: \(isDark ? "#2a2a3e" : "#f9f9f9"); border: 1px solid \(borderColor); border-radius: 4px; padding: 4px 8px; color: \(fg); font-size: 13px; width: 180px; }
        .progress-bar-container { padding: 0 16px 8px; background: \(toolbarBg); }
        .progress-bar { height: 6px; background: \(isDark ? "#333" : "#ddd"); border-radius: 3px; cursor: pointer; position: relative; }
        .progress-fill { height: 100%; background: \(accentColor); border-radius: 3px; width: 0%; transition: width 0.1s linear; }
        .canvas-container { flex: 1; overflow: hidden; position: relative; cursor: grab; background: \(canvasBg); }
        .canvas-container:active { cursor: grabbing; }
        #note-canvas { position: absolute; top: 0; left: 0; }
        #print-container { display: none; }
        @media print {
            .note-player { display: none !important; }
            #print-container { display: block; }
            #print-container canvas { display: block; page-break-after: always; width: 100%; height: auto; }
            #print-container canvas:last-child { page-break-after: avoid; }
            @page { margin: 0; }
        }
        """
    }

    // MARK: - JavaScript

    private static func playerJS(hasAudio: Bool) -> String {
        return """
        (function() {
        'use strict';
        var data = NOTE_DATA;
        var curves = data.curves;
        var recordings = data.recordings;
        var totalCurves = data.totalCurves || curves.length;
        var pageCount = data.pageCount;
        var images = data.images || [];
        var hwIndex = data.handwritingIndex || [];
        var canvas = document.getElementById('note-canvas');
        var ctx = canvas.getContext('2d');
        var container = document.getElementById('canvas-container');
        var currentPage = 0;
        var zoom = 1;
        var panX = 0, panY = 0;
        var isPanning = false;
        var panStartX = 0, panStartY = 0;
        var visibleCurveCount = curves.length;  // how many curves to show (sequential)
        var highlightedCurves = [];

        // Note coordinate system (from paper attributes)
        var pageW = data.pageWidth || 583.8;
        var pageH = data.pageHeight || 732;
        var noteW = pageW;
        var noteH = pageH * pageCount;

        function resizeCanvas() {
            var rect = container.getBoundingClientRect();
            canvas.width = rect.width * 2;
            canvas.height = rect.height * 2;
            canvas.style.width = rect.width + 'px';
            canvas.style.height = rect.height + 'px';
            // Fit-to-width for continuous scroll
            var hMargin = 16;
            zoom = (rect.width - hMargin * 2) / pageW;
            panX = hMargin;
            panY = -currentPage * pageH * zoom + 16;
            draw();
        }
        window.addEventListener('resize', resizeCanvas);

        function draw() {
            var w = canvas.width / 2;
            var h = canvas.height / 2;
            ctx.save();
            ctx.setTransform(2, 0, 0, 2, 0, 0);
            ctx.clearRect(0, 0, w, h);
            ctx.translate(panX, panY);
            ctx.scale(zoom, zoom);

            // Visible Y range in note coordinates
            var visYStart = -panY / zoom;
            var visYEnd = visYStart + (h / zoom);
            var totalNoteH = pageH * pageCount;

            // Draw single continuous white background
            ctx.fillStyle = '#fff';
            ctx.fillRect(0, 0, pageW, totalNoteH);
            ctx.strokeStyle = '#ccc';
            ctx.lineWidth = 0.5;
            ctx.strokeRect(0, 0, pageW, totalNoteH);

            // Draw all images in visible range
            for (var ii = 0; ii < loadedImages.length; ii++) {
                var img = loadedImages[ii];
                if (img.el && img.el.complete) {
                    var imgH = img.h || img.el.naturalHeight;
                    if (img.y + imgH > visYStart && img.y < visYEnd) {
                        ctx.drawImage(img.el, img.x, img.y, img.w || img.el.naturalWidth, imgH);
                    }
                }
            }

            // Draw all strokes in visible range
            var count = Math.min(visibleCurveCount, curves.length);
            for (var i = 0; i < count; i++) {
                var c = curves[i];
                var pts = c.p;
                if (pts.length < 2) continue;
                // Skip strokes outside visible area
                if (pts[0][1] < visYStart - 100 || pts[0][1] > visYEnd + 100) continue;
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (var j = 1; j < pts.length; j++) {
                    if (j + 1 < pts.length) {
                        var cx = (pts[j][0] + pts[j+1][0]) / 2;
                        var cy = (pts[j][1] + pts[j+1][1]) / 2;
                        ctx.quadraticCurveTo(pts[j][0], pts[j][1], cx, cy);
                    } else {
                        ctx.lineTo(pts[j][0], pts[j][1]);
                    }
                }
                ctx.strokeStyle = c.c;
                ctx.lineWidth = c.w;
                ctx.lineCap = 'round';
                ctx.lineJoin = 'round';
                ctx.globalAlpha = c.a;
                ctx.stroke();
                ctx.globalAlpha = 1;
            }
            for (var hi = 0; hi < highlightedCurves.length; hi++) {
                var idx = highlightedCurves[hi];
                if (idx >= count) continue;
                var hc = curves[idx];
                var hpts = hc.p;
                if (hpts.length < 2) continue;
                ctx.beginPath();
                ctx.moveTo(hpts[0][0], hpts[0][1]);
                for (var hj = 1; hj < hpts.length; hj++) { ctx.lineTo(hpts[hj][0], hpts[hj][1]); }
                ctx.strokeStyle = 'rgba(74,144,217,0.6)';
                ctx.lineWidth = hc.w + 4;
                ctx.stroke();
            }
            ctx.restore();
        }

        var loadedImages = [];
        for (var li = 0; li < images.length; li++) {
            var el = new Image();
            el.onload = function() { draw(); };
            el.src = images[li].data;
            loadedImages.push({ el: el, x: images[li].x || 0, y: images[li].y || 0, w: images[li].w || 0, h: images[li].h || 0 });
        }

        \(hasAudio ? audioJS() : "")

        container.addEventListener('wheel', function(e) {
            e.preventDefault();
            if (e.ctrlKey) {
                // Pinch-to-zoom (trackpad) or Ctrl+scroll (mouse)
                var factor = e.deltaY < 0 ? 1.05 : 0.95;
                var rect = container.getBoundingClientRect();
                var mx = e.clientX - rect.left;
                var my = e.clientY - rect.top;
                panX = mx - factor * (mx - panX);
                panY = my - factor * (my - panY);
                zoom *= factor;
            } else {
                // Two-finger scroll → pan (continuous scrolling through pages)
                panX -= e.deltaX;
                panY -= e.deltaY;
            }
            updatePageFromScroll();
            draw();
        }, { passive: false });

        container.addEventListener('mousedown', function(e) {
            isPanning = true;
            panStartX = e.clientX - panX;
            panStartY = e.clientY - panY;
            container.style.cursor = 'grabbing';
        });
        window.addEventListener('mousemove', function(e) {
            if (!isPanning) return;
            panX = e.clientX - panStartX;
            panY = e.clientY - panStartY;
            updatePageFromScroll();
            draw();
        });
        window.addEventListener('mouseup', function() {
            isPanning = false;
            container.style.cursor = 'grab';
        });

        var lastTouchDist = 0;
        container.addEventListener('touchstart', function(e) {
            if (e.touches.length === 2) {
                var dx = e.touches[0].clientX - e.touches[1].clientX;
                var dy = e.touches[0].clientY - e.touches[1].clientY;
                lastTouchDist = Math.sqrt(dx*dx + dy*dy);
            } else if (e.touches.length === 1) {
                isPanning = true;
                panStartX = e.touches[0].clientX - panX;
                panStartY = e.touches[0].clientY - panY;
            }
        }, { passive: true });
        container.addEventListener('touchmove', function(e) {
            if (e.touches.length === 2) {
                e.preventDefault();
                var dx = e.touches[0].clientX - e.touches[1].clientX;
                var dy = e.touches[0].clientY - e.touches[1].clientY;
                var dist = Math.sqrt(dx*dx + dy*dy);
                if (lastTouchDist > 0) { zoom *= dist / lastTouchDist; draw(); }
                lastTouchDist = dist;
            } else if (e.touches.length === 1 && isPanning) {
                panX = e.touches[0].clientX - panStartX;
                panY = e.touches[0].clientY - panStartY;
                draw();
            }
        }, { passive: false });
        container.addEventListener('touchend', function() { isPanning = false; lastTouchDist = 0; });

        \(hasAudio ? clickToSeekJS() : "")

        var pageDisplay = document.getElementById('page-display');
        function updatePageFromScroll() {
            // Detect current page from panY position
            var viewCenterY = (-panY + container.getBoundingClientRect().height / 2) / zoom;
            currentPage = Math.max(0, Math.min(pageCount - 1, Math.floor(viewCenterY / pageH)));
            pageDisplay.textContent = (currentPage + 1) + ' / ' + pageCount;
        }
        function goToPage(p) {
            currentPage = Math.max(0, Math.min(pageCount - 1, p));
            panY = -(currentPage * pageH * zoom) + 16;
            pageDisplay.textContent = (currentPage + 1) + ' / ' + pageCount;
            draw();
        }
        document.getElementById('btn-prev').addEventListener('click', function() {
            goToPage(currentPage - 1);
        });
        document.getElementById('btn-next').addEventListener('click', function() {
            goToPage(currentPage + 1);
        });
        document.getElementById('btn-fullscreen').addEventListener('click', function() {
            var el = document.getElementById('note-player');
            if (document.fullscreenElement) { document.exitFullscreen(); }
            else { el.requestFullscreen(); }
        });

        document.getElementById('btn-pdf').addEventListener('click', function() {
            var printDiv = document.getElementById('print-container');
            // Clear previous
            while (printDiv.firstChild) printDiv.removeChild(printDiv.firstChild);
            // Per-page bounds: prefer data.pageBounds (note-core-swift 0.1.4+)
            // else fall back to equal-split pageH × pageCount. This is the
            // #77 fix path: exact gutter-driven boundaries instead of drift-
            // prone multiplication.
            var pageBounds = data.pageBounds || null;
            function pageYStart(pi) {
                return pageBounds && pageBounds[pi] ? pageBounds[pi].yStart : pi * pageH;
            }
            function pageYEnd(pi) {
                return pageBounds && pageBounds[pi] ? pageBounds[pi].yEnd : (pi + 1) * pageH;
            }
            // Allocate a stroke to its majority-overlap page (3+ page spans
            // use midpoint). Prevents cross-boundary cuts per #77.
            function allocateStroke(minSy, maxSy) {
                var bestIdx = -1, bestOverlap = -1, overlapPages = 0;
                for (var api = 0; api < pageCount; api++) {
                    var ys = pageYStart(api), ye = pageYEnd(api);
                    var overlap = Math.max(0, Math.min(maxSy, ye) - Math.max(minSy, ys));
                    if (overlap > 0) {
                        overlapPages++;
                        if (overlap > bestOverlap) { bestOverlap = overlap; bestIdx = api; }
                    }
                }
                if (overlapPages >= 3) {
                    var midY = (minSy + maxSy) / 2;
                    for (var mpi = 0; mpi < pageCount; mpi++) {
                        if (midY >= pageYStart(mpi) && midY < pageYEnd(mpi)) return mpi;
                    }
                }
                return bestIdx;
            }
            // Render each page to a separate canvas
            var scale = 2;  // HiDPI
            for (var pi = 0; pi < pageCount; pi++) {
                var pYStart = pageYStart(pi);
                var pYEnd = pageYEnd(pi);
                var pHActual = pYEnd - pYStart;
                var pc = document.createElement('canvas');
                pc.width = pageW * scale;
                pc.height = pHActual * scale;
                pc.style.width = pageW + 'pt';
                pc.style.height = pHActual + 'pt';
                var pctx = pc.getContext('2d');
                pctx.scale(scale, scale);
                pctx.fillStyle = '#fff';
                pctx.fillRect(0, 0, pageW, pHActual);
                // Translate so page content (at pYStart in note coords) starts at y=0
                pctx.translate(0, -pYStart);
                // Draw images (bounding-box overlap allocation)
                for (var ii = 0; ii < loadedImages.length; ii++) {
                    var img = loadedImages[ii];
                    if (img.el && img.el.complete) {
                        var imgH = img.h || img.el.naturalHeight;
                        if (allocateStroke(img.y, img.y + imgH) === pi) {
                            pctx.drawImage(img.el, img.x, img.y, img.w || img.el.naturalWidth, imgH);
                        }
                    }
                }
                // Draw strokes (bounding-box overlap allocation — no first-point cut)
                for (var si = 0; si < curves.length; si++) {
                    var sc = curves[si];
                    var spts = sc.p;
                    if (spts.length < 2) continue;
                    var sMinY = spts[0][1], sMaxY = spts[0][1];
                    for (var sk = 1; sk < spts.length; sk++) {
                        if (spts[sk][1] < sMinY) sMinY = spts[sk][1];
                        if (spts[sk][1] > sMaxY) sMaxY = spts[sk][1];
                    }
                    if (allocateStroke(sMinY, sMaxY) !== pi) continue;
                    pctx.beginPath();
                    pctx.moveTo(spts[0][0], spts[0][1]);
                    for (var sj = 1; sj < spts.length; sj++) {
                        if (sj + 1 < spts.length) {
                            var scx = (spts[sj][0] + spts[sj+1][0]) / 2;
                            var scy = (spts[sj][1] + spts[sj+1][1]) / 2;
                            pctx.quadraticCurveTo(spts[sj][0], spts[sj][1], scx, scy);
                        } else {
                            pctx.lineTo(spts[sj][0], spts[sj][1]);
                        }
                    }
                    pctx.strokeStyle = sc.c;
                    pctx.lineWidth = sc.w;
                    pctx.lineCap = 'round';
                    pctx.lineJoin = 'round';
                    pctx.globalAlpha = sc.a;
                    pctx.stroke();
                    pctx.globalAlpha = 1;
                }
                printDiv.appendChild(pc);
            }
            window.print();
        });

        var searchInput = document.getElementById('search-input');
        if (searchInput && hwIndex.length > 0) {
            searchInput.addEventListener('input', function() {
                var q = searchInput.value.toLowerCase().trim();
                highlightedCurves = [];
                if (q.length > 0) {
                    for (var si = 0; si < hwIndex.length; si++) {
                        if (hwIndex[si].text.toLowerCase().indexOf(q) >= 0) {
                            for (var sk = hwIndex[si].start; sk < hwIndex[si].end; sk++) {
                                highlightedCurves.push(sk);
                            }
                        }
                    }
                }
                draw();
            });
        }

        resizeCanvas();
        goToPage(0);
        })();
        """
    }

    private static func audioJS() -> String {
        return """
        var currentRecIdx = 0;
        var isPlaying = false;
        var totalDuration = recordings.reduce(function(s, r) { return s + r.duration; }, 0);
        var cumulativeDurations = [];
        (function() {
            var acc = 0;
            for (var ri = 0; ri < recordings.length; ri++) { cumulativeDurations.push(acc); acc += recordings[ri].duration; }
        })();
        var audioEl = document.createElement('audio');
        audioEl.preload = 'auto';
        if (AUDIO_URIS.length > 0) audioEl.src = AUDIO_URIS[0];
        document.body.appendChild(audioEl);
        var btnPlay = document.getElementById('btn-play');
        var speedSelect = document.getElementById('speed-select');
        var timeDisplay = document.getElementById('time-display');
        var progressBar = document.getElementById('progress-bar');
        var progressFill = document.getElementById('progress-fill');
        function formatTime(s) {
            var h = Math.floor(s / 3600);
            var m = Math.floor((s % 3600) / 60);
            var sec = Math.floor(s % 60);
            if (h > 0) return h + ':' + (m < 10 ? '0' : '') + m + ':' + (sec < 10 ? '0' : '') + sec;
            return m + ':' + (sec < 10 ? '0' : '') + sec;
        }
        function getGlobalTime() { return cumulativeDurations[currentRecIdx] + audioEl.currentTime; }
        function seekToGlobal(t) {
            var idx = 0;
            for (var si = 0; si < recordings.length; si++) {
                if (t >= cumulativeDurations[si] && (si === recordings.length - 1 || t < cumulativeDurations[si + 1])) { idx = si; break; }
            }
            if (idx !== currentRecIdx) { currentRecIdx = idx; audioEl.src = AUDIO_URIS[idx]; }
            audioEl.currentTime = t - cumulativeDurations[idx];
            updateVisibleStrokes(t);
        }
        function updateVisibleStrokes(globalTime) {
            // Linear mapping: stroke progress = audio progress
            var progress = totalDuration > 0 ? globalTime / totalDuration : 1;
            var count = Math.min(Math.floor(progress * totalCurves), totalCurves);
            visibleCurveCount = count;
            draw();
        }
        btnPlay.addEventListener('click', function() {
            if (isPlaying) {
                audioEl.pause();
                btnPlay.textContent = '\\u25B6';
                isPlaying = false;
            } else {
                updateVisibleStrokes(getGlobalTime());
                audioEl.play();
                btnPlay.textContent = '\\u23F8';
                isPlaying = true;
            }
        });
        speedSelect.addEventListener('change', function() { audioEl.playbackRate = parseFloat(speedSelect.value); });
        audioEl.addEventListener('ended', function() {
            if (currentRecIdx < recordings.length - 1) { currentRecIdx++; audioEl.src = AUDIO_URIS[currentRecIdx]; audioEl.play(); }
            else { isPlaying = false; btnPlay.textContent = '\\u25B6'; visibleCurveCount = curves.length; draw(); }
        });
        progressBar.addEventListener('click', function(e) {
            var rect = progressBar.getBoundingClientRect();
            var pct = (e.clientX - rect.left) / rect.width;
            seekToGlobal(pct * totalDuration);
            if (isPlaying) audioEl.play();
        });
        function animationLoop() {
            if (isPlaying) {
                var gt = getGlobalTime();
                progressFill.style.width = (gt / totalDuration * 100) + '%';
                timeDisplay.textContent = formatTime(gt) + ' / ' + formatTime(totalDuration);
                updateVisibleStrokes(gt);
            }
            requestAnimationFrame(animationLoop);
        }
        timeDisplay.textContent = formatTime(0) + ' / ' + formatTime(totalDuration);
        requestAnimationFrame(animationLoop);
        """
    }

    private static func clickToSeekJS() -> String {
        return """
        canvas.addEventListener('click', function(e) {
            if (timeline.length === 0) return;
            var rect = container.getBoundingClientRect();
            var cx = (e.clientX - rect.left - panX) / zoom;
            var cy = (e.clientY - rect.top - panY) / zoom;
            var bestDist = Infinity, bestIdx = -1;
            for (var ci = 0; ci < Math.min(visibleCurveCount, curves.length); ci++) {
                var pts = curves[ci].p;
                for (var pi = 0; pi < pts.length; pi++) {
                    var dx = pts[pi][0] - cx, dy = pts[pi][1] - cy;
                    var d = dx*dx + dy*dy;
                    if (d < bestDist) { bestDist = d; bestIdx = ci; }
                }
            }
            if (bestIdx >= 0 && bestDist < 400) {
                var seekTime = (bestIdx / totalCurves) * totalDuration;
                seekToGlobal(seekTime);
            }
        });
        """
    }

    private static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
